/**
 * Input validation helpers for socket event data.
 */

/** Whitelist of valid player actions */
const VALID_ACTIONS = new Set(['fold', 'check', 'call', 'raise', 'allin']);

/** Strip HTML tags from a string */
export function stripHtmlTags(input: string): string {
  return input.replace(/<[^>]*>/g, '');
}

/** Validate that an action name is in the whitelist */
export function isValidAction(action: unknown): action is string {
  return typeof action === 'string' && VALID_ACTIONS.has(action);
}

/** Validate a raise amount (must be a finite, non-negative integer) */
export function isValidRaiseAmount(amount: unknown): amount is number {
  return typeof amount === 'number' && Number.isFinite(amount) && amount >= 0 && Number.isInteger(amount);
}

/** Validate room creation parameters */
export function validateRoomCreation(data: {
  bigBlind?: unknown;
  startingChips?: unknown;
  maxPlayers?: unknown;
}): { valid: boolean; error?: string } {
  if (data.bigBlind !== undefined) {
    if (typeof data.bigBlind !== 'number' || !Number.isFinite(data.bigBlind) || data.bigBlind < 10 || data.bigBlind > 100000) {
      return { valid: false, error: 'Big blind must be between 10 and 100,000' };
    }
  }
  if (data.maxPlayers !== undefined) {
    if (typeof data.maxPlayers !== 'number' || !Number.isInteger(data.maxPlayers) || data.maxPlayers < 2 || data.maxPlayers > 9) {
      return { valid: false, error: 'Max players must be between 2 and 9' };
    }
  }
  if (data.startingChips !== undefined) {
    if (typeof data.startingChips !== 'number' || !Number.isFinite(data.startingChips) || data.startingChips < 100 || data.startingChips > 10000000) {
      return { valid: false, error: 'Starting chips must be between 100 and 10,000,000' };
    }
  }
  return { valid: true };
}

/** Validate a room ID (non-empty string) */
export function isValidRoomId(roomId: unknown): roomId is string {
  return typeof roomId === 'string' && roomId.length > 0;
}

/** Sanitize a display name: strip HTML, trim, limit to 20 chars */
export function sanitizeDisplayName(name: unknown): string {
  if (typeof name !== 'string' || name.trim().length === 0) {
    return 'Player';
  }
  return stripHtmlTags(name).trim().substring(0, 20);
}
