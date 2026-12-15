"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.reportAppCheckDiagnostic = void 0;
const app_1 = require("firebase-admin/app");
const firestore_1 = require("firebase-admin/firestore");
const params_1 = require("firebase-functions/params");
const https_1 = require("firebase-functions/v2/https");
const diagnosticProcessor_1 = require("./diagnosticProcessor");
(0, app_1.initializeApp)();
const db = (0, firestore_1.getFirestore)();
const diagnosticTicketSecret = (0, params_1.defineSecret)('DIAGNOSTIC_TICKET_SECRET');
class FirestoreDiagnosticStore {
    async recordWithGuards(params) {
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
            const inSameWindow = now.getTime() - windowStartMs < diagnosticProcessor_1.RATE_LIMIT_WINDOW_MS;
            if (inSameWindow && currentCount >= maxReportsInWindow) {
                return 'rate_limited';
            }
            const dupSnap = await tx.get(existingDupQuery);
            tx.set(jtiRef, {
                used_at: firestore_1.Timestamp.fromDate(now),
                expires_at: firestore_1.Timestamp.fromDate(record.expires_at),
            });
            if (inSameWindow) {
                tx.set(rateRef, {
                    count: currentCount + 1,
                    updated_at: firestore_1.Timestamp.fromDate(now),
                }, { merge: true });
            }
            else {
                tx.set(rateRef, {
                    window_start: firestore_1.Timestamp.fromDate(now),
                    count: 1,
                    updated_at: firestore_1.Timestamp.fromDate(now),
                });
            }
            if (!dupSnap.empty) {
                const dupDoc = dupSnap.docs[0];
                tx.update(dupDoc.ref, {
                    occurrence_count: firestore_1.FieldValue.increment(record.occurrence_count),
                    last_seen_at: firestore_1.Timestamp.fromDate(now),
                });
                return 'deduplicated';
            }
            tx.set(diagCol.doc(record.diagnostic_id), {
                ...record,
                created_at: firestore_1.Timestamp.fromDate(record.created_at),
                expires_at: firestore_1.Timestamp.fromDate(record.expires_at),
            });
            return 'created';
        });
    }
}
const firestoreStore = new FirestoreDiagnosticStore();
exports.reportAppCheckDiagnostic = (0, https_1.onRequest)({
    region: 'me-central1',
    maxInstances: 5,
    memory: '256MiB',
    timeoutSeconds: 15,
    secrets: [diagnosticTicketSecret],
    cors: false,
}, async (req, res) => {
    const rawBody = typeof req.rawBody !== 'undefined'
        ? req.rawBody.toString('utf8')
        : typeof req.body === 'string'
            ? req.body
            : JSON.stringify(req.body ?? {});
    const result = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: req.method,
        rawBody,
        authorizationHeader: req.header('authorization'),
        ticketSecret: diagnosticTicketSecret.value(),
        store: firestoreStore,
    });
    res.status(result.status).json(result.body);
});
//# sourceMappingURL=index.js.map