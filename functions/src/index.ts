import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, Timestamp } from 'firebase-admin/firestore';
import { defineSecret } from 'firebase-functions/params';
import { onRequest } from 'firebase-functions/v2/https';
import {
  DiagnosticRecordInput,
  DiagnosticStore,
  processDiagnosticRequest,
  RATE_LIMIT_WINDOW_MS,
} from './diagnosticProcessor';

initializeApp();
const db = getFirestore();
const diagnosticTicketSecret = defineSecret('DIAGNOSTIC_TICKET_SECRET');

class FirestoreDiagnosticStore implements DiagnosticStore {
  async recordWithGuards(params: {
    jti: string;
    subjectHash: string;
    maxReportsInWindow: number;
    record: DiagnosticRecordInput;
    now: Date;
  }): Promise<'created' | 'deduplicated' | 'replayed' | 'rate_limited'> {
    const { jti, subjectHash, maxReportsInWindow, record, now } = params;
    const jtiRef = db.collection('used_diagnostic_tickets').doc(jti);
    const rateRef = db.collection('diag_rate_limits').doc(subjectHash);
    const diagCol = db.collection('app_check_diagnostics');

    const existingDupQuery = diagCol
      .where('dedup_fingerprint', '==', record.dedup_fingerprint)
      .limit(1);

    return db.runTransaction(async (tx) => {
      const jtiSnap = await tx.get(jtiRef);
      if (jtiSnap.exists) {
        return 'replayed';
      }

      const rateSnap = await tx.get(rateRef);
      const rateData = rateSnap.data();
      const windowStartMs = rateData?.window_start?.toMillis?.() ?? 0;
      const currentCount = typeof rateData?.count === 'number' ? rateData.count : 0;
      const inSameWindow = now.getTime() - windowStartMs < RATE_LIMIT_WINDOW_MS;

      if (inSameWindow && currentCount >= maxReportsInWindow) {
        return 'rate_limited';
      }

      const dupSnap = await tx.get(existingDupQuery);

      tx.set(jtiRef, {
        used_at: Timestamp.fromDate(now),
        expires_at: Timestamp.fromDate(record.expires_at),
      });

      if (inSameWindow) {
        tx.set(
          rateRef,
          {
            count: currentCount + 1,
            updated_at: Timestamp.fromDate(now),
          },
          { merge: true },
        );
      } else {
        tx.set(rateRef, {
          window_start: Timestamp.fromDate(now),
          count: 1,
          updated_at: Timestamp.fromDate(now),
        });
      }

      if (!dupSnap.empty) {
        const dupDoc = dupSnap.docs[0];
        tx.update(dupDoc.ref, {
          occurrence_count: FieldValue.increment(record.occurrence_count),
          last_seen_at: Timestamp.fromDate(now),
        });
        return 'deduplicated';
      }

      tx.set(diagCol.doc(record.diagnostic_id), {
        ...record,
        created_at: Timestamp.fromDate(record.created_at),
        expires_at: Timestamp.fromDate(record.expires_at),
      });
      return 'created';
    });
  }
}

const firestoreStore = new FirestoreDiagnosticStore();

export const reportAppCheckDiagnostic = onRequest(
  {
    region: 'me-central1',
    maxInstances: 5,
    memory: '256MiB',
    timeoutSeconds: 15,
    secrets: [diagnosticTicketSecret],
    cors: false,
  },
  async (req, res) => {
    const rawBody =
      typeof req.rawBody !== 'undefined'
        ? req.rawBody.toString('utf8')
        : typeof req.body === 'string'
          ? req.body
          : JSON.stringify(req.body ?? {});

    const result = await processDiagnosticRequest({
      method: req.method,
      rawBody,
      authorizationHeader: req.header('authorization'),
      ticketSecret: diagnosticTicketSecret.value(),
      store: firestoreStore,
    });

    res.status(result.status).json(result.body);
  },
);
