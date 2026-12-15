import assert from 'node:assert/strict';
import test from 'node:test';
import { SignJWT } from 'jose';
import {
  DiagnosticRecordInput,
  DiagnosticStore,
  processDiagnosticRequest,
} from '../src/diagnosticProcessor';
import { MAX_PAYLOAD_BYTES } from '../src/schema';
import { TICKET_AUDIENCE, TICKET_ISSUER } from '../src/ticketVerifier';

const TEST_SECRET = 'rwnaqk_test_diagnostic_ticket_secret_key_min_32_bytes';

class InMemoryDiagnosticStore implements DiagnosticStore {
  usedJtis = new Set<string>();
  rateCounts = new Map<string, number>();
  records: DiagnosticRecordInput[] = [];
  shouldThrow = false;
  rateLimitThreshold: number | null = null;

  async recordWithGuards(params: {
    jti: string;
    subjectHash: string;
    maxReportsInWindow: number;
    record: DiagnosticRecordInput;
    now: Date;
  }): Promise<'created' | 'deduplicated' | 'replayed' | 'rate_limited'> {
    if (this.shouldThrow) {
      throw new Error('Simulated Firestore outage');
    }
    if (this.usedJtis.has(params.jti)) {
      return 'replayed';
    }
    const current = this.rateCounts.get(params.subjectHash) ?? 0;
    const limit = this.rateLimitThreshold ?? params.maxReportsInWindow;
    if (current >= limit) {
      return 'rate_limited';
    }

    this.usedJtis.add(params.jti);
    this.rateCounts.set(params.subjectHash, current + 1);

    const existing = this.records.find(
      (r) => r.dedup_fingerprint === params.record.dedup_fingerprint,
    );
    if (existing) {
      existing.occurrence_count += params.record.occurrence_count;
      return 'deduplicated';
    }

    this.records.push(params.record);
    return 'created';
  }
}

async function signTicket(options?: {
  secret?: string;
  jti?: string;
  sub?: string;
  scope?: string;
  iatOffsetSec?: number;
  expOffsetSec?: number;
}): Promise<string> {
  const nowSec = Math.floor(Date.now() / 1000);
  const iat = nowSec + (options?.iatOffsetSec ?? 0);
  const exp = nowSec + (options?.expOffsetSec ?? 300);

  return new SignJWT({
    scope: options?.scope ?? 'diag:write',
  })
    .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
    .setIssuer(TICKET_ISSUER)
    .setAudience(TICKET_AUDIENCE)
    .setSubject(options?.sub ?? 'sub_hash_abc123')
    .setJti(options?.jti ?? `jti_${Math.random().toString(36).slice(2)}`)
    .setIssuedAt(iat)
    .setExpirationTime(exp)
    .sign(new TextEncoder().encode(options?.secret ?? TEST_SECRET));
}

function validPayload(overrides: Record<string, unknown> = {}): string {
  return JSON.stringify({
    diagnostic_id: 'AC-7F92K1B4',
    error_code: 'AC_TOKEN_ATTESTATION_FAILED',
    error_stage: 'TOKEN_ACQUISITION',
    error_type: 'PlatformException',
    error_message: 'Play Integrity failed for user@example.com',
    stack_trace: '#0 main (package:rwnaqk/main.dart:10)',
    app_version: '1.0.0',
    build_number: '7',
    platform: 'android',
    os_version: '14 (SDK 34)',
    device_manufacturer: 'samsung',
    device_model: 'SM-A546E',
    environment: 'release',
    account_type: 'customer',
    report_source: 'realtime',
    retry_count: 0,
    is_local: true,
    ...overrides,
  });
}

test('accepts valid ticket and scrubs sensitive text', async () => {
  const store = new InMemoryDiagnosticStore();
  const ticket = await signTicket();
  const res = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(res.status, 201);
  assert.equal(res.body.ok, true);
  assert.equal(store.records.length, 1);
  assert.equal(
    store.records[0].error_message,
    'Play Integrity failed for [REDACTED_EMAIL]',
  );
});

test('rejects expired ticket', async () => {
  const store = new InMemoryDiagnosticStore();
  const ticket = await signTicket({ iatOffsetSec: -600, expOffsetSec: -120 });
  const res = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(res.status, 401);
  assert.equal(res.body.error_code, 'TICKET_EXPIRED');
});

test('rejects forged ticket signed with wrong secret', async () => {
  const store = new InMemoryDiagnosticStore();
  const ticket = await signTicket({ secret: 'forged_secret_key_that_is_32_bytes_long' });
  const res = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(res.status, 401);
  assert.equal(res.body.error_code, 'INVALID_TICKET');
});

test('prevents ticket replay with same jti', async () => {
  const store = new InMemoryDiagnosticStore();
  const ticket = await signTicket({ jti: 'jti_replay_1' });

  const first = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });
  const second = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(first.status, 201);
  assert.equal(second.status, 409);
  assert.equal(second.body.error_code, 'TICKET_ALREADY_USED');
});

test('rejects payload larger than 8KB', async () => {
  const store = new InMemoryDiagnosticStore();
  const ticket = await signTicket();
  const oversized = validPayload({
    stack_trace: 'x'.repeat(MAX_PAYLOAD_BYTES + 200),
  });

  const res = await processDiagnosticRequest({
    method: 'POST',
    rawBody: oversized,
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(res.status, 413);
  assert.equal(res.body.error_code, 'PAYLOAD_TOO_LARGE');
});

test('rejects unknown fields in payload', async () => {
  const store = new InMemoryDiagnosticStore();
  const ticket = await signTicket();
  const res = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload({ unexpected_field: 'hack' }),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(res.status, 400);
  assert.equal(res.body.error_code, 'INVALID_SCHEMA');
});

test('rejects invalid payload missing required fields', async () => {
  const store = new InMemoryDiagnosticStore();
  const ticket = await signTicket();
  const res = await processDiagnosticRequest({
    method: 'POST',
    rawBody: JSON.stringify({ diagnostic_id: 'BAD' }),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(res.status, 400);
  assert.equal(res.body.error_code, 'INVALID_SCHEMA');
});

test('enforces rate limit per subject', async () => {
  const store = new InMemoryDiagnosticStore();
  store.rateLimitThreshold = 1;

  const t1 = await signTicket({ jti: 'jti_r1', sub: 'sub_1' });
  const t2 = await signTicket({ jti: 'jti_r2', sub: 'sub_1' });

  const r1 = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${t1}`,
    ticketSecret: TEST_SECRET,
    store,
  });
  const r2 = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload({ diagnostic_id: 'AC-9K22M8Q1' }),
    authorizationHeader: `Bearer ${t2}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(r1.status, 201);
  assert.equal(r2.status, 429);
  assert.equal(r2.body.error_code, 'RATE_LIMIT_EXCEEDED');
});

test('handles Firestore failure safely without leaking internal details', async () => {
  const store = new InMemoryDiagnosticStore();
  store.shouldThrow = true;
  const ticket = await signTicket();

  const res = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${ticket}`,
    ticketSecret: TEST_SECRET,
    store,
  });

  assert.equal(res.status, 500);
  assert.equal(res.body.error_code, 'DIAGNOSTIC_STORAGE_UNAVAILABLE');
  assert.equal(JSON.stringify(res.body).includes('Simulated'), false);
});

test('rejects missing authorization and invalid scope', async () => {
  const store = new InMemoryDiagnosticStore();

  const missing = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    ticketSecret: TEST_SECRET,
    store,
  });
  assert.equal(missing.status, 401);

  const wrongScopeTicket = await signTicket({ scope: 'admin:read' });
  const wrongScope = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload(),
    authorizationHeader: `Bearer ${wrongScopeTicket}`,
    ticketSecret: TEST_SECRET,
    store,
  });
  assert.equal(wrongScope.status, 403);
  assert.equal(wrongScope.body.error_code, 'INVALID_SCOPE');
});

test('accepts restricted guest ticket with shorter retention and stricter rate limit', async () => {
  const store = new InMemoryDiagnosticStore();
  const now = new Date();
  for (let i = 1; i <= 10; i++) {
    const res = await processDiagnosticRequest({
      method: 'POST',
      rawBody: validPayload({ diagnostic_id: `AC-GUEST00${i}`, account_type: 'guest' }),
      authorizationHeader: `Bearer ${await signTicket({ jti: `g${i}`, sub: 'guest_ip_1', scope: 'diag:write:guest' })}`,
      ticketSecret: TEST_SECRET,
      store,
      now,
    });
    assert.equal(res.status, 201);
    if (i === 1) {
      assert.equal(store.records[0].account_type, 'guest');
      const retentionDays = Math.round(
        (store.records[0].expires_at.getTime() - now.getTime()) / (24 * 60 * 60 * 1000),
      );
      assert.equal(retentionDays, 7);
    }
  }

  const r11 = await processDiagnosticRequest({
    method: 'POST',
    rawBody: validPayload({ diagnostic_id: 'AC-GUEST011', account_type: 'guest' }),
    authorizationHeader: `Bearer ${await signTicket({ jti: 'g11', sub: 'guest_ip_1', scope: 'diag:write:guest' })}`,
    ticketSecret: TEST_SECRET,
    store,
    now,
  });
  assert.equal(r11.status, 429);
  assert.equal(r11.body.error_code, 'RATE_LIMIT_EXCEEDED');
});
