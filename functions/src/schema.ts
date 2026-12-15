import { z } from 'zod';

export const MAX_PAYLOAD_BYTES = 8 * 1024; // 8 KB

export const ALLOWED_STAGES = [
  'FIREBASE_INITIALIZATION',
  'APP_CHECK_INITIALIZATION',
  'TOKEN_ACQUISITION',
  'TOKEN_REFRESH',
  'API_REQUEST',
  'API_403_RESPONSE',
  'REPORT_SUBMISSION',
] as const;

export const ALLOWED_ENVIRONMENTS = ['debug', 'profile', 'release'] as const;
export const ALLOWED_PLATFORMS = ['android', 'ios', 'web', 'unknown'] as const;
export const ALLOWED_ACCOUNT_TYPES = ['customer', 'guest', 'anonymous'] as const;
export const ALLOWED_REPORT_SOURCES = ['realtime', 'offline_queue'] as const;

export const DiagnosticPayloadSchema = z
  .object({
    diagnostic_id: z
      .string()
      .regex(/^AC-[A-Z0-9]{6,12}$/, 'Invalid diagnostic_id format'),
    error_code: z.string().min(2).max(80),
    error_stage: z.enum(ALLOWED_STAGES),
    error_type: z.string().min(1).max(80).optional().default('UnknownError'),
    error_message: z.string().min(1).max(500),
    stack_trace: z.string().max(3000).optional().default(''),
    app_version: z.string().min(1).max(32),
    build_number: z.string().min(1).max(24),
    platform: z.enum(ALLOWED_PLATFORMS),
    os_version: z.string().min(1).max(64),
    device_manufacturer: z.string().min(1).max(64),
    device_model: z.string().min(1).max(64),
    environment: z.enum(ALLOWED_ENVIRONMENTS),
    account_type: z.enum(ALLOWED_ACCOUNT_TYPES).optional().default('customer'),
    report_source: z.enum(ALLOWED_REPORT_SOURCES).optional().default('realtime'),
    retry_count: z.number().int().min(0).max(5).optional().default(0),
    is_local: z.boolean().optional().default(true),
    dedup_fingerprint: z.string().min(8).max(64).optional(),
    occurrence_count: z.number().int().min(1).max(1000).optional().default(1),
    created_at: z.string().datetime().optional(),
  })
  .strict();

export type DiagnosticPayload = z.infer<typeof DiagnosticPayloadSchema>;

const JWT_RE = /eyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+/g;
const BEARER_RE = /Bearer\s+[A-Za-z0-9\-._~+/]+=*/gi;
const EMAIL_RE = /[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/g;
const PHONE_RE = /\+?\d[\d\s\-]{7,14}\d/g;

export function scrubSensitiveText(input: string, maxLength: number): string {
  const cleaned = input
    .replace(JWT_RE, '[REDACTED_JWT]')
    .replace(BEARER_RE, 'Bearer [REDACTED]')
    .replace(EMAIL_RE, '[REDACTED_EMAIL]')
    .replace(PHONE_RE, '[REDACTED_PHONE]')
    .trim();
  return cleaned.length > maxLength ? `${cleaned.slice(0, maxLength - 3)}...` : cleaned;
}
