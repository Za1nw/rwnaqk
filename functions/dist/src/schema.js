"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.DiagnosticPayloadSchema = exports.ALLOWED_REPORT_SOURCES = exports.ALLOWED_ACCOUNT_TYPES = exports.ALLOWED_PLATFORMS = exports.ALLOWED_ENVIRONMENTS = exports.ALLOWED_STAGES = exports.MAX_PAYLOAD_BYTES = void 0;
exports.scrubSensitiveText = scrubSensitiveText;
const zod_1 = require("zod");
exports.MAX_PAYLOAD_BYTES = 8 * 1024; // 8 KB
exports.ALLOWED_STAGES = [
    'FIREBASE_INITIALIZATION',
    'APP_CHECK_INITIALIZATION',
    'TOKEN_ACQUISITION',
    'TOKEN_REFRESH',
    'API_REQUEST',
    'API_403_RESPONSE',
    'REPORT_SUBMISSION',
];
exports.ALLOWED_ENVIRONMENTS = ['debug', 'profile', 'release'];
exports.ALLOWED_PLATFORMS = ['android', 'ios', 'web', 'unknown'];
exports.ALLOWED_ACCOUNT_TYPES = ['customer', 'guest', 'anonymous'];
exports.ALLOWED_REPORT_SOURCES = ['realtime', 'offline_queue'];
exports.DiagnosticPayloadSchema = zod_1.z
    .object({
    diagnostic_id: zod_1.z
        .string()
        .regex(/^AC-[A-Z0-9]{6,12}$/, 'Invalid diagnostic_id format'),
    error_code: zod_1.z.string().min(2).max(80),
    error_stage: zod_1.z.enum(exports.ALLOWED_STAGES),
    error_type: zod_1.z.string().min(1).max(80).optional().default('UnknownError'),
    error_message: zod_1.z.string().min(1).max(500),
    stack_trace: zod_1.z.string().max(3000).optional().default(''),
    app_version: zod_1.z.string().min(1).max(32),
    build_number: zod_1.z.string().min(1).max(24),
    platform: zod_1.z.enum(exports.ALLOWED_PLATFORMS),
    os_version: zod_1.z.string().min(1).max(64),
    device_manufacturer: zod_1.z.string().min(1).max(64),
    device_model: zod_1.z.string().min(1).max(64),
    environment: zod_1.z.enum(exports.ALLOWED_ENVIRONMENTS),
    account_type: zod_1.z.enum(exports.ALLOWED_ACCOUNT_TYPES).optional().default('customer'),
    report_source: zod_1.z.enum(exports.ALLOWED_REPORT_SOURCES).optional().default('realtime'),
    retry_count: zod_1.z.number().int().min(0).max(5).optional().default(0),
    is_local: zod_1.z.boolean().optional().default(true),
    dedup_fingerprint: zod_1.z.string().min(8).max(64).optional(),
    occurrence_count: zod_1.z.number().int().min(1).max(1000).optional().default(1),
    created_at: zod_1.z.string().datetime().optional(),
})
    .strict();
const JWT_RE = /eyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+/g;
const BEARER_RE = /Bearer\s+[A-Za-z0-9\-._~+/]+=*/gi;
const EMAIL_RE = /[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/g;
const PHONE_RE = /\+?\d[\d\s\-]{7,14}\d/g;
function scrubSensitiveText(input, maxLength) {
    const cleaned = input
        .replace(JWT_RE, '[REDACTED_JWT]')
        .replace(BEARER_RE, 'Bearer [REDACTED]')
        .replace(EMAIL_RE, '[REDACTED_EMAIL]')
        .replace(PHONE_RE, '[REDACTED_PHONE]')
        .trim();
    return cleaned.length > maxLength ? `${cleaned.slice(0, maxLength - 3)}...` : cleaned;
}
//# sourceMappingURL=schema.js.map