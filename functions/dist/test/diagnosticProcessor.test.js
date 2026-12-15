"use strict";
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
const strict_1 = __importDefault(require("node:assert/strict"));
const node_test_1 = __importDefault(require("node:test"));
const jose_1 = require("jose");
const diagnosticProcessor_1 = require("../src/diagnosticProcessor");
const schema_1 = require("../src/schema");
const ticketVerifier_1 = require("../src/ticketVerifier");
const TEST_SECRET = 'rwnaqk_test_diagnostic_ticket_secret_key_min_32_bytes';
class InMemoryDiagnosticStore {
    usedJtis = new Set();
    rateCounts = new Map();
    records = [];
    shouldThrow = false;
    rateLimitThreshold = null;
    async recordWithGuards(params) {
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
        const existing = this.records.find((r) => r.dedup_fingerprint === params.record.dedup_fingerprint);
        if (existing) {
            existing.occurrence_count += params.record.occurrence_count;
            return 'deduplicated';
        }
        this.records.push(params.record);
        return 'created';
    }
}
async function signTicket(options) {
    const nowSec = Math.floor(Date.now() / 1000);
    const iat = nowSec + (options?.iatOffsetSec ?? 0);
    const exp = nowSec + (options?.expOffsetSec ?? 300);
    return new jose_1.SignJWT({
        scope: options?.scope ?? 'diag:write',
    })
        .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
        .setIssuer(ticketVerifier_1.TICKET_ISSUER)
        .setAudience(ticketVerifier_1.TICKET_AUDIENCE)
        .setSubject(options?.sub ?? 'sub_hash_abc123')
        .setJti(options?.jti ?? `jti_${Math.random().toString(36).slice(2)}`)
        .setIssuedAt(iat)
        .setExpirationTime(exp)
        .sign(new TextEncoder().encode(options?.secret ?? TEST_SECRET));
}
function validPayload(overrides = {}) {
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
(0, node_test_1.default)('accepts valid ticket and scrubs sensitive text', async () => {
    const store = new InMemoryDiagnosticStore();
    const ticket = await signTicket();
    const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(res.status, 201);
    strict_1.default.equal(res.body.ok, true);
    strict_1.default.equal(store.records.length, 1);
    strict_1.default.equal(store.records[0].error_message, 'Play Integrity failed for [REDACTED_EMAIL]');
});
(0, node_test_1.default)('rejects expired ticket', async () => {
    const store = new InMemoryDiagnosticStore();
    const ticket = await signTicket({ iatOffsetSec: -600, expOffsetSec: -120 });
    const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(res.status, 401);
    strict_1.default.equal(res.body.error_code, 'TICKET_EXPIRED');
});
(0, node_test_1.default)('rejects forged ticket signed with wrong secret', async () => {
    const store = new InMemoryDiagnosticStore();
    const ticket = await signTicket({ secret: 'forged_secret_key_that_is_32_bytes_long' });
    const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(res.status, 401);
    strict_1.default.equal(res.body.error_code, 'INVALID_TICKET');
});
(0, node_test_1.default)('prevents ticket replay with same jti', async () => {
    const store = new InMemoryDiagnosticStore();
    const ticket = await signTicket({ jti: 'jti_replay_1' });
    const first = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    const second = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(first.status, 201);
    strict_1.default.equal(second.status, 409);
    strict_1.default.equal(second.body.error_code, 'TICKET_ALREADY_USED');
});
(0, node_test_1.default)('rejects payload larger than 8KB', async () => {
    const store = new InMemoryDiagnosticStore();
    const ticket = await signTicket();
    const oversized = validPayload({
        stack_trace: 'x'.repeat(schema_1.MAX_PAYLOAD_BYTES + 200),
    });
    const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: oversized,
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(res.status, 413);
    strict_1.default.equal(res.body.error_code, 'PAYLOAD_TOO_LARGE');
});
(0, node_test_1.default)('rejects unknown fields in payload', async () => {
    const store = new InMemoryDiagnosticStore();
    const ticket = await signTicket();
    const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload({ unexpected_field: 'hack' }),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(res.status, 400);
    strict_1.default.equal(res.body.error_code, 'INVALID_SCHEMA');
});
(0, node_test_1.default)('rejects invalid payload missing required fields', async () => {
    const store = new InMemoryDiagnosticStore();
    const ticket = await signTicket();
    const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: JSON.stringify({ diagnostic_id: 'BAD' }),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(res.status, 400);
    strict_1.default.equal(res.body.error_code, 'INVALID_SCHEMA');
});
(0, node_test_1.default)('enforces rate limit per subject', async () => {
    const store = new InMemoryDiagnosticStore();
    store.rateLimitThreshold = 1;
    const t1 = await signTicket({ jti: 'jti_r1', sub: 'sub_1' });
    const t2 = await signTicket({ jti: 'jti_r2', sub: 'sub_1' });
    const r1 = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${t1}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    const r2 = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload({ diagnostic_id: 'AC-9K22M8Q1' }),
        authorizationHeader: `Bearer ${t2}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(r1.status, 201);
    strict_1.default.equal(r2.status, 429);
    strict_1.default.equal(r2.body.error_code, 'RATE_LIMIT_EXCEEDED');
});
(0, node_test_1.default)('handles Firestore failure safely without leaking internal details', async () => {
    const store = new InMemoryDiagnosticStore();
    store.shouldThrow = true;
    const ticket = await signTicket();
    const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${ticket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(res.status, 500);
    strict_1.default.equal(res.body.error_code, 'DIAGNOSTIC_STORAGE_UNAVAILABLE');
    strict_1.default.equal(JSON.stringify(res.body).includes('Simulated'), false);
});
(0, node_test_1.default)('rejects missing authorization and invalid scope', async () => {
    const store = new InMemoryDiagnosticStore();
    const missing = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(missing.status, 401);
    const wrongScopeTicket = await signTicket({ scope: 'admin:read' });
    const wrongScope = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload(),
        authorizationHeader: `Bearer ${wrongScopeTicket}`,
        ticketSecret: TEST_SECRET,
        store,
    });
    strict_1.default.equal(wrongScope.status, 403);
    strict_1.default.equal(wrongScope.body.error_code, 'INVALID_SCOPE');
});
(0, node_test_1.default)('accepts restricted guest ticket with shorter retention and stricter rate limit', async () => {
    const store = new InMemoryDiagnosticStore();
    const now = new Date();
    for (let i = 1; i <= 10; i++) {
        const res = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
            method: 'POST',
            rawBody: validPayload({ diagnostic_id: `AC-GUEST00${i}`, account_type: 'guest' }),
            authorizationHeader: `Bearer ${await signTicket({ jti: `g${i}`, sub: 'guest_ip_1', scope: 'diag:write:guest' })}`,
            ticketSecret: TEST_SECRET,
            store,
            now,
        });
        strict_1.default.equal(res.status, 201);
        if (i === 1) {
            strict_1.default.equal(store.records[0].account_type, 'guest');
            const retentionDays = Math.round((store.records[0].expires_at.getTime() - now.getTime()) / (24 * 60 * 60 * 1000));
            strict_1.default.equal(retentionDays, 7);
        }
    }
    const r11 = await (0, diagnosticProcessor_1.processDiagnosticRequest)({
        method: 'POST',
        rawBody: validPayload({ diagnostic_id: 'AC-GUEST011', account_type: 'guest' }),
        authorizationHeader: `Bearer ${await signTicket({ jti: 'g11', sub: 'guest_ip_1', scope: 'diag:write:guest' })}`,
        ticketSecret: TEST_SECRET,
        store,
        now,
    });
    strict_1.default.equal(r11.status, 429);
    strict_1.default.equal(r11.body.error_code, 'RATE_LIMIT_EXCEEDED');
});
//# sourceMappingURL=diagnosticProcessor.test.js.map