"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.GUEST_RETENTION_DAYS = exports.RETENTION_DAYS = exports.GUEST_RATE_LIMIT_MAX_REPORTS = exports.RATE_LIMIT_MAX_REPORTS = exports.RATE_LIMIT_WINDOW_MS = void 0;
exports.processDiagnosticRequest = processDiagnosticRequest;
const node_crypto_1 = require("node:crypto");
const schema_1 = require("./schema");
const ticketVerifier_1 = require("./ticketVerifier");
exports.RATE_LIMIT_WINDOW_MS = 15 * 60 * 1000; // 15 minutes
exports.RATE_LIMIT_MAX_REPORTS = 15;
exports.GUEST_RATE_LIMIT_MAX_REPORTS = 10;
exports.RETENTION_DAYS = 30;
exports.GUEST_RETENTION_DAYS = 7;
async function processDiagnosticRequest(params) {
    const now = params.now ?? new Date();
    if (params.method.toUpperCase() !== 'POST') {
        return { status: 405, body: { ok: false, error_code: 'METHOD_NOT_ALLOWED' } };
    }
    if (Buffer.byteLength(params.rawBody, 'utf8') > schema_1.MAX_PAYLOAD_BYTES) {
        return { status: 413, body: { ok: false, error_code: 'PAYLOAD_TOO_LARGE' } };
    }
    const authHeader = params.authorizationHeader?.trim() ?? '';
    if (!authHeader.toLowerCase().startsWith('bearer ')) {
        return { status: 401, body: { ok: false, error_code: 'MISSING_TICKET' } };
    }
    const ticketToken = authHeader.slice(7).trim();
    let ticket;
    try {
        ticket = await (0, ticketVerifier_1.verifyDiagnosticTicket)(ticketToken, params.ticketSecret, Math.floor(now.getTime() / 1000));
    }
    catch (err) {
        if (err instanceof ticketVerifier_1.TicketVerificationError) {
            const status = err.code === 'INVALID_SCOPE' ? 403 : 401;
            return { status, body: { ok: false, error_code: err.code } };
        }
        return { status: 401, body: { ok: false, error_code: 'INVALID_TICKET' } };
    }
    let parsedJson;
    try {
        parsedJson = JSON.parse(params.rawBody);
    }
    catch {
        return { status: 400, body: { ok: false, error_code: 'INVALID_JSON' } };
    }
    const validation = schema_1.DiagnosticPayloadSchema.safeParse(parsedJson);
    if (!validation.success) {
        return { status: 400, body: { ok: false, error_code: 'INVALID_SCHEMA' } };
    }
    const data = validation.data;
    const dedupFingerprint = data.dedup_fingerprint ??
        computeDedupFingerprint(data, now);
    const retentionDays = ticket.isGuest ? exports.GUEST_RETENTION_DAYS : exports.RETENTION_DAYS;
    const maxReportsInWindow = ticket.isGuest
        ? exports.GUEST_RATE_LIMIT_MAX_REPORTS
        : exports.RATE_LIMIT_MAX_REPORTS;
    const expiresAt = new Date(now.getTime() + retentionDays * 24 * 60 * 60 * 1000);
    const record = {
        diagnostic_id: data.diagnostic_id,
        event_type: 'app_check_failure',
        error_code: data.error_code,
        error_stage: data.error_stage,
        error_type: data.error_type,
        error_message: (0, schema_1.scrubSensitiveText)(data.error_message, 500),
        stack_trace: (0, schema_1.scrubSensitiveText)(data.stack_trace, 3000),
        app_version: data.app_version,
        build_number: data.build_number,
        platform: data.platform,
        os_version: data.os_version,
        device_manufacturer: data.device_manufacturer,
        device_model: data.device_model,
        environment: data.environment,
        account_type: ticket.isGuest
            ? (data.account_type === 'guest' ? 'guest' : 'anonymous')
            : data.account_type,
        report_source: data.report_source,
        retry_count: data.retry_count,
        is_local: data.is_local,
        dedup_fingerprint: dedupFingerprint,
        occurrence_count: data.occurrence_count,
        created_at: now,
        expires_at: expiresAt,
    };
    try {
        const outcome = await params.store.recordWithGuards({
            jti: ticket.jti,
            subjectHash: ticket.sub,
            maxReportsInWindow,
            record,
            now,
        });
        if (outcome === 'replayed') {
            return { status: 409, body: { ok: false, error_code: 'TICKET_ALREADY_USED' } };
        }
        if (outcome === 'rate_limited') {
            return { status: 429, body: { ok: false, error_code: 'RATE_LIMIT_EXCEEDED' } };
        }
        return {
            status: 201,
            body: {
                ok: true,
                diagnostic_id: data.diagnostic_id,
                deduplicated: outcome === 'deduplicated',
            },
        };
    }
    catch (err) {
        console.error('[reportAppCheckDiagnostic] Firestore write failed:', err);
        return {
            status: 500,
            body: { ok: false, error_code: 'DIAGNOSTIC_STORAGE_UNAVAILABLE' },
        };
    }
}
function computeDedupFingerprint(data, now) {
    const hourBucket = `${now.getUTCFullYear()}-${now.getUTCMonth()}-${now.getUTCDate()}T${now.getUTCHours()}`;
    const raw = `${data.error_stage}|${data.error_code}|${data.app_version}|${data.device_model}|${hourBucket}`;
    return (0, node_crypto_1.createHash)('sha256').update(raw).digest('hex').slice(0, 16);
}
//# sourceMappingURL=diagnosticProcessor.js.map