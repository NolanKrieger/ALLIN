// --- ELO Rating Service for Sit-and-Go Tournaments ---

import admin from 'firebase-admin';
import { env } from '../environment';
import { RoomState } from '../types';

const isDevMode = () => env.nodeEnv === 'development';
const isBot = (uid: string) => uid.startsWith('bot_');

// Guard against processing the same SNG room twice
const processedRooms = new Set<string>();

const DEFAULT_ELO = 1000;
const ELO_FLOOR = 100;
const K_FACTOR_NEW = 32;    // < 30 SNG games played
const K_FACTOR_ESTABLISHED = 24;
const NEW_PLAYER_THRESHOLD = 30;

/** Placement result for a single player in a SNG */
export interface SngPlacement {
  uid: string;
  displayName: string;
  place: number;       // 1 = winner, 2 = second, etc.
  chips: number;
  oldElo: number;
  newElo: number;
  eloDelta: number;
  sngGamesPlayed: number;
}

/**
 * Determine final placements from room state.
 * Active players (sorted by chips desc) are ranked first,
 * then eliminated players in reverse elimination order (last out = highest rank).
 */
export function determinePlacements(room: RoomState): Array<{ uid: string; displayName: string; chips: number }> {
  // Players still in the room, sorted by chips (winner first)
  const active = [...room.players].sort((a, b) => b.chips - a.chips);

  // Eliminated players: last eliminated = best placement among eliminated
  const eliminated = [...(room.eliminatedPlayers ?? [])].reverse();

  const results: Array<{ uid: string; displayName: string; chips: number }> = [];

  for (const p of active) {
    results.push({ uid: p.uid, displayName: p.displayName, chips: p.chips });
  }
  for (const p of eliminated) {
    // Avoid duplicates (shouldn't happen, but guard against it)
    if (!results.some(r => r.uid === p.uid)) {
      results.push({ uid: p.uid, displayName: p.displayName, chips: 0 });
    }
  }

  return results;
}

/** Calculate expected score using standard Elo formula */
function expectedScore(ratingA: number, ratingB: number): number {
  return 1 / (1 + Math.pow(10, (ratingB - ratingA) / 400));
}

/**
 * Calculate Elo changes for all players using pairwise comparisons.
 * Each player is compared to every other player.
 * 1st place scores 1.0 vs everyone, last place scores 0.0 vs everyone.
 * Middle placements get proportional scores.
 */
export function calculateEloChanges(
  placements: Array<{ uid: string; chips: number }>,
  ratings: Map<string, { elo: number; gamesPlayed: number }>,
): Map<string, { oldElo: number; newElo: number; delta: number }> {
  const results = new Map<string, { oldElo: number; newElo: number; delta: number }>();
  const n = placements.length;

  for (let i = 0; i < n; i++) {
    const playerUid = placements[i].uid;
    const playerData = ratings.get(playerUid) ?? { elo: DEFAULT_ELO, gamesPlayed: 0 };
    const playerElo = playerData.elo;
    const kFactor = playerData.gamesPlayed < NEW_PLAYER_THRESHOLD ? K_FACTOR_NEW : K_FACTOR_ESTABLISHED;

    // Bots always stay at 1000
    if (isBot(playerUid)) {
      results.set(playerUid, { oldElo: DEFAULT_ELO, newElo: DEFAULT_ELO, delta: 0 });
      continue;
    }

    let totalDelta = 0;

    for (let j = 0; j < n; j++) {
      if (i === j) continue;

      const opponentUid = placements[j].uid;
      const opponentElo = (ratings.get(opponentUid) ?? { elo: DEFAULT_ELO }).elo;

      // Actual score: 1.0 if placed higher (lower index), 0.0 if lower, 0.5 if tied
      let actualScore: number;
      if (i < j) {
        actualScore = 1.0;
      } else if (i > j) {
        actualScore = 0.0;
      } else {
        actualScore = 0.5;
      }

      const expected = expectedScore(playerElo, opponentElo);
      totalDelta += kFactor * (actualScore - expected);
    }

    // Normalize by number of opponents for multi-player (prevents inflated changes)
    const delta = Math.round(totalDelta / (n - 1));
    const newElo = Math.max(ELO_FLOOR, playerElo + delta);

    results.set(playerUid, {
      oldElo: playerElo,
      newElo,
      delta: newElo - playerElo,
    });
  }

  return results;
}

/** Fetch ELO ratings and SNG game counts from Firestore for all human players */
export async function fetchRatings(
  uids: string[],
): Promise<Map<string, { elo: number; gamesPlayed: number }>> {
  const ratings = new Map<string, { elo: number; gamesPlayed: number }>();

  // Bots get default rating
  for (const uid of uids) {
    if (isBot(uid)) {
      ratings.set(uid, { elo: DEFAULT_ELO, gamesPlayed: 0 });
    }
  }

  if (isDevMode()) {
    // Dev mode: everyone gets default
    for (const uid of uids) {
      if (!ratings.has(uid)) {
        ratings.set(uid, { elo: DEFAULT_ELO, gamesPlayed: 0 });
      }
    }
    return ratings;
  }

  const humanUids = uids.filter(uid => !isBot(uid));
  if (humanUids.length === 0) return ratings;

  try {
    const db = admin.firestore();
    const docs = await Promise.all(
      humanUids.map(uid => db.collection('users').doc(uid).get()),
    );

    for (let i = 0; i < humanUids.length; i++) {
      const data = docs[i].data();
      ratings.set(humanUids[i], {
        elo: data?.eloRating ?? DEFAULT_ELO,
        gamesPlayed: data?.sngGamesPlayed ?? 0,
      });
    }
  } catch (e) {
    console.error('[EloService] fetchRatings failed:', e);
    // Fall back to defaults
    for (const uid of humanUids) {
      if (!ratings.has(uid)) {
        ratings.set(uid, { elo: DEFAULT_ELO, gamesPlayed: 0 });
      }
    }
  }

  return ratings;
}

/** Update ELO ratings and SNG game counts in Firestore */
export async function updateEloInFirestore(
  placements: SngPlacement[],
): Promise<void> {
  if (isDevMode()) return;

  try {
    const db = admin.firestore();
    const batch = db.batch();

    for (const p of placements) {
      if (isBot(p.uid)) continue;

      const userRef = db.collection('users').doc(p.uid);
      const updates: Record<string, any> = {
        eloRating: p.newElo,
        sngGamesPlayed: admin.firestore.FieldValue.increment(1),
      };

      // Award sitAndGoWins for 1st place
      if (p.place === 1) {
        updates.sitAndGoWins = admin.firestore.FieldValue.increment(1);
      }

      batch.update(userRef, updates);
    }

    await batch.commit();
    console.log(`[EloService] Updated ELO for ${placements.filter(p => !isBot(p.uid)).length} players`);
  } catch (e) {
    console.error('[EloService] updateEloInFirestore failed:', e);
  }
}

/** Record SNG result to audit log (fire-and-forget) */
export function recordSngResult(data: {
  roomId: string;
  placements: SngPlacement[];
}): void {
  if (isDevMode()) return;

  admin
    .firestore()
    .collection('sng_history')
    .add({
      roomId: data.roomId,
      placements: data.placements.map(p => ({
        uid: p.uid,
        displayName: p.displayName,
        place: p.place,
        chips: p.chips,
        oldElo: p.oldElo,
        newElo: p.newElo,
        eloDelta: p.eloDelta,
      })),
      timestamp: Date.now(),
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    })
    .catch(e => {
      console.error('[EloService] recordSngResult failed:', e);
    });
}

/**
 * Full SNG completion handler: determine placements, calculate ELO,
 * update Firestore, and return results for broadcasting.
 */
export async function handleSngCompletion(
  room: RoomState,
): Promise<{ placements: SngPlacement[] } | null> {
  // Only handle sit-and-go games
  if (room.gameType !== 'sitandgo') return null;

  const playersWithChips = room.players.filter(p => p.chips > 0);
  if (playersWithChips.length > 1) return null; // Tournament not over yet

  // Prevent duplicate processing for the same room
  if (processedRooms.has(room.id)) return null;
  processedRooms.add(room.id);
  // Cleanup after 60s to prevent memory leak
  setTimeout(() => processedRooms.delete(room.id), 60_000);

  const orderedPlayers = determinePlacements(room);
  const uids = orderedPlayers.map(p => p.uid);

  // Fetch current ratings
  const ratings = await fetchRatings(uids);

  // Calculate ELO changes
  const eloChanges = calculateEloChanges(
    orderedPlayers.map(p => ({ uid: p.uid, chips: p.chips })),
    ratings,
  );

  // Build final placements
  const placements: SngPlacement[] = orderedPlayers.map((p, index) => {
    const change = eloChanges.get(p.uid) ?? { oldElo: DEFAULT_ELO, newElo: DEFAULT_ELO, delta: 0 };
    const ratingData = ratings.get(p.uid) ?? { elo: DEFAULT_ELO, gamesPlayed: 0 };
    return {
      uid: p.uid,
      displayName: p.displayName,
      place: index + 1,
      chips: p.chips,
      oldElo: change.oldElo,
      newElo: change.newElo,
      eloDelta: change.delta,
      sngGamesPlayed: ratingData.gamesPlayed + 1,
    };
  });

  // Update Firestore (ELO + game counts)
  await updateEloInFirestore(placements);

  // Audit log
  recordSngResult({ roomId: room.id, placements });

  console.log(`[EloService] SNG complete for room ${room.id}: ${placements.map(p => `${p.displayName}(#${p.place}, ${p.eloDelta > 0 ? '+' : ''}${p.eloDelta})`).join(', ')}`);

  return { placements };
}
