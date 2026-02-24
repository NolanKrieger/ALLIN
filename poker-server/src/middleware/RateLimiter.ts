/**
 * Per-player, per-event sliding window rate limiter.
 * Tracks timestamps of recent requests and rejects when the limit is exceeded.
 */

interface RateLimit {
  maxRequests: number;
  windowMs: number;
}

/** Rate limit rules per event name */
const RATE_LIMITS: Record<string, RateLimit> = {
  'game:action': { maxRequests: 5, windowMs: 2000 },
  'room:create': { maxRequests: 3, windowMs: 10000 },
  'balance:get': { maxRequests: 3, windowMs: 10000 },
  'room:join': { maxRequests: 3, windowMs: 10000 },
};

/** Sliding window: socketId:event -> timestamps[] */
const windows = new Map<string, number[]>();

/**
 * Check whether a request is allowed under the rate limit.
 * Returns true if the request is allowed, false if rate-limited.
 */
export function checkRateLimit(socketId: string, event: string): boolean {
  const rule = RATE_LIMITS[event];
  if (!rule) return true; // No limit configured for this event

  const key = `${socketId}:${event}`;
  const now = Date.now();
  const cutoff = now - rule.windowMs;

  let timestamps = windows.get(key);
  if (!timestamps) {
    timestamps = [];
    windows.set(key, timestamps);
  }

  // Remove expired entries
  while (timestamps.length > 0 && timestamps[0] <= cutoff) {
    timestamps.shift();
  }

  if (timestamps.length >= rule.maxRequests) {
    return false; // Rate limited
  }

  timestamps.push(now);
  return true;
}

/**
 * Clean up tracking data for a disconnected socket.
 * Call this on socket disconnect to prevent memory leaks.
 */
export function clearRateLimitData(socketId: string): void {
  for (const key of windows.keys()) {
    if (key.startsWith(`${socketId}:`)) {
      windows.delete(key);
    }
  }
}
