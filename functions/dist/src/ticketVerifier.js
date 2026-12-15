"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.TicketVerificationError = exports.MAX_TICKET_TTL_SECONDS = exports.GUEST_SCOPE = exports.REQUIRED_SCOPE = exports.TICKET_AUDIENCE = exports.TICKET_ISSUER = void 0;
exports.verifyDiagnosticTicket = verifyDiagnosticTicket;
const jose_1 = require("jose");
exports.TICKET_ISSUER = 'rwnaqk-laravel';
exports.TICKET_AUDIENCE = 'rwnaqk-appcheck-diagnostics';
exports.REQUIRED_SCOPE = 'diag:write';
exports.GUEST_SCOPE = 'diag:write:guest';
exports.MAX_TICKET_TTL_SECONDS = 600; // 10 minutes
class TicketVerificationError extends Error {
    code;
    constructor(code, message) {
        super(message);
        this.code = code;
        this.name = 'TicketVerificationError';
    }
}
exports.TicketVerificationError = TicketVerificationError;
async function verifyDiagnosticTicket(token, secret, nowEpochSeconds = Math.floor(Date.now() / 1000)) {
    if (!token || !token.trim()) {
        throw new TicketVerificationError('MISSING_TICKET', 'Missing diagnostic ticket.');
    }
    const cleanSecret = secret.trim();
    if (!cleanSecret || cleanSecret.length < 32) {
        throw new TicketVerificationError('SERVER_MISCONFIGURED', 'Ticket secret is not configured.');
    }
    let payload;
    try {
        const key = new TextEncoder().encode(cleanSecret);
        const verified = await (0, jose_1.jwtVerify)(token.trim(), key, {
            algorithms: ['HS256'],
            issuer: exports.TICKET_ISSUER,
            audience: exports.TICKET_AUDIENCE,
            currentDate: new Date(nowEpochSeconds * 1000),
            clockTolerance: 5,
        });
        payload = verified.payload;
    }
    catch (err) {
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
    if (scope !== exports.REQUIRED_SCOPE && scope !== exports.GUEST_SCOPE) {
        throw new TicketVerificationError('INVALID_SCOPE', 'Ticket scope is not permitted.');
    }
    if (exp - iat > exports.MAX_TICKET_TTL_SECONDS + 5) {
        throw new TicketVerificationError('INVALID_TTL', 'Ticket lifetime exceeds allowed maximum.');
    }
    return { jti, sub, scope, isGuest: scope === exports.GUEST_SCOPE, iat, exp };
}
//# sourceMappingURL=ticketVerifier.js.map