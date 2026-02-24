import { RoomState } from '../types';

export type TimeoutCallback = (roomId: string) => void;

/**
 * Server-enforced turn timer.
 * Manages per-room timers that auto-fold when time expires.
 */
export class TurnTimerManager {
  private timers = new Map<string, NodeJS.Timeout>();
  private onTimeout: TimeoutCallback;

  constructor(onTimeout: TimeoutCallback) {
    this.onTimeout = onTimeout;
  }

  /** Start or reset a turn timer for a room */
  startTimer(roomId: string, turnTimeLimitSeconds: number): void {
    this.clearTimer(roomId);

    // Add 1 second grace period
    const timeoutMs = (turnTimeLimitSeconds + 1) * 1000;

    const timer = setTimeout(() => {
      this.timers.delete(roomId);
      this.onTimeout(roomId);
    }, timeoutMs);

    this.timers.set(roomId, timer);
  }

  /** Clear a timer for a room */
  clearTimer(roomId: string): void {
    const existing = this.timers.get(roomId);
    if (existing) {
      clearTimeout(existing);
      this.timers.delete(roomId);
    }
  }

  /** Clear all timers */
  clearAll(): void {
    for (const timer of this.timers.values()) {
      clearTimeout(timer);
    }
    this.timers.clear();
  }
}
