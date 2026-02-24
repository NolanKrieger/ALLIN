import admin from 'firebase-admin';
import { env } from '../environment';
import { RoomState } from '../types';

const isDevMode = () => env.nodeEnv === 'development';
const isBot = (uid: string) => uid.startsWith('bot_');

/** Get a player's chip balance from Firestore */
export async function getBalance(uid: string): Promise<number> {
  if (isDevMode()) return -1; // Dev mode: no real balance tracking
  if (isBot(uid)) return 999999;

  try {
    const doc = await admin.firestore().collection('users').doc(uid).get();
    return doc.data()?.chips ?? 0;
  } catch (e) {
    console.error(`[ChipService] getBalance failed for ${uid}:`, e);
    return 0;
  }
}

/** Deduct buy-in from player's Firestore balance using a transaction */
export async function deductBuyIn(
  uid: string,
  amount: number,
): Promise<{ success: boolean; newBalance?: number; error?: string }> {
  if (isBot(uid)) return { success: true, newBalance: 999999 };
  if (isDevMode()) return { success: true }; // Dev mode: don't send fake balance to client
  if (amount <= 0) return { success: true, newBalance: 0 };

  try {
    const db = admin.firestore();
    const userRef = db.collection('users').doc(uid);

    const result = await db.runTransaction(async (tx) => {
      const doc = await tx.get(userRef);
      const currentChips = doc.data()?.chips ?? 0;

      if (currentChips < amount) {
        return { success: false as const, error: 'Insufficient chips' };
      }

      const newBalance = currentChips - amount;
      tx.update(userRef, { chips: newBalance });
      return { success: true as const, newBalance };
    });

    return result;
  } catch (e) {
    console.error(`[ChipService] deductBuyIn failed for ${uid}:`, e);
    return { success: false, error: 'Server error during buy-in' };
  }
}

/** Credit chips to a player's Firestore balance */
export async function creditChips(uid: string, amount: number): Promise<void> {
  if (isBot(uid)) return;
  if (isDevMode()) return;
  if (amount <= 0) return;

  try {
    await admin
      .firestore()
      .collection('users')
      .doc(uid)
      .update({ chips: admin.firestore.FieldValue.increment(amount) });
    console.log(`[ChipService] Credited ${amount} chips to ${uid}`);
  } catch (e) {
    console.error(`[ChipService] creditChips failed for ${uid}:`, e);
  }
}

/** Record a game result for auditing (fire-and-forget) */
export function recordGameResult(data: {
  roomId: string;
  gameType: string;
  players: Array<{
    uid: string;
    buyIn: number;
    cashOut: number;
    netResult: number;
  }>;
  winnerIds?: string[];
  winningHand?: string | null;
}): void {
  if (isDevMode()) return;

  // Fire-and-forget - don't block on this
  admin
    .firestore()
    .collection('game_history')
    .add({
      ...data,
      timestamp: Date.now(),
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    })
    .catch((e) => {
      console.error('[ChipService] recordGameResult failed:', e);
    });
}

/** Refund all players in active rooms (for graceful shutdown) */
export async function refundActiveRooms(rooms: RoomState[]): Promise<void> {
  if (isDevMode()) return;

  const promises: Promise<void>[] = [];

  for (const room of rooms) {
    for (const player of room.players) {
      if (!isBot(player.uid) && player.chips > 0) {
        promises.push(creditChips(player.uid, player.chips));
      }
    }
  }

  if (promises.length > 0) {
    console.log(`[ChipService] Refunding ${promises.length} players across ${rooms.length} rooms...`);
    await Promise.allSettled(promises);
    console.log('[ChipService] Refund complete');
  }
}
