import { jwtVerify } from 'jose';

export const TICKET_ISSUER = 'rwnaqk-laravel';
export const TICKET_AUDIENCE = 'rwnaqk-appcheck-diagnostics';
export const REQUIRED_SCOPE = 'diag:write';
export const GUEST_SCOPE = 'diag:write:guest';
export const MAX_TICKET_TTL_SECONDS = 600; // 10 minutes

export interface VerifiedDiagnosticTicket {
  jti: string;
  sub: string;
  scope: string;
  isGuest: boolean;
  iat: number;
  exp: number;
}

export class TicketVerificationError extends Error {
  constructor(
    public readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = 'TicketVerificationError';
  }
}

export async function verifyDiagnosticTicket(
  token: string,
  secret: string,
  nowEpochSeconds = Math.floor(Date.now() / 1000),
): Promise<VerifiedDiagnosticTicket> {
  if (!token || !token.trim()) {
    throw new TicketVerificationError('MISSING_TICKET', 'Missing diagnostic ticket.');
  }
  const cleanSecret = secret.trim();
  if (!cleanSecret || cleanSecret.length < 32) {
    throw new TicketVerificationError('SERVER_MISCONFIGURED', 'Ticket secret is not configured.');
  }

  let payload: Record<string, unknown>;
  try {
    const key = new TextEncoder().encode(cleanSecret);
    const verified = await jwtVerify(token.trim(), key, {
      algorithms: ['HS256'],
      issuer: TICKET_ISSUER,
      audience: TICKET_AUDIENCE,
      currentDate: new Date(nowEpochSeconds * 1000),
      clockTolerance: 5,
    });
    payload = verified.payload as Record<string, unknown>;
  } catch (err) {
    const message = err instanceof Error ? err.message : '';
    if (message.toLowerCase().includes('exp')) {
      throw new TicketVerificationError('TICKET_EXPIRED', 'Diagnostic ticket has expired.');
    }
    throw new TicketVerificationError('INVALID_TICKET', 'Invalid diagnostic ticket.');
  }

  const jti = typeof payload.jti === 'string' ? payload.jti.trim() : '';
  const sub = typeof payload.sub === 'string' ? payload.sub.trim() : '';
  const scope = typeof payload.scope === 'string' ? payload.scope.trim() : '';
  const iat = typeof payload.iat === 'number' ? payload.iat : 0;
  const exp = typeof payload.exp === 'number' ? payload.exp : 0;

  if (!jti || !sub) {
    throw new TicketVerificationError('INVALID_TICKET', 'Ticket missing required claims.');
  }

  if (scope !== REQUIRED_SCOPE && scope !== GUEST_SCOPE) {
    throw new TicketVerificationError('INVALID_SCOPE', 'Ticket scope is not permitted.');
  }

  if (exp - iat > MAX_TICKET_TTL_SECONDS + 5) {
    throw new TicketVerificationError('INVALID_TTL', 'Ticket lifetime exceeds allowed maximum.');
  }

  return { jti, sub, scope, isGuest: scope === GUEST_SCOPE, iat, exp };
}
