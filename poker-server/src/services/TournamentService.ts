import { Server } from "socket.io";
import {
  Tournament,
  TournamentStatus,
  TournamentPlayer,
  BlindLevel,
  TournamentSummary,
  toTournamentSummary,
  RoomState,
  RoomStatus,
  GamePhase,
  GamePlayer,
} from "../types";
import { RoomManager } from "../rooms/RoomManager";
import { createRoom } from "../rooms/Room";
import { startGame, newHand } from "../engine/GameEngine";
import { generateBots, isBot } from "../engine/BotAI";
import { deductBuyIn, creditChips, recordGameResult } from "./ChipService";
import {
  fetchRatings,
  calculateEloChanges,
  updateEloInFirestore,
  recordSngResult,
  SngPlacement,
} from "./EloService";

const isBotUid = (uid: string) => uid.startsWith("bot_");

/** Standard MTT blind ladder (5 min levels) */
const DEFAULT_BLIND_STRUCTURE: BlindLevel[] = [
  { level: 1, smallBlind: 25, bigBlind: 50, durationSec: 300 },
  { level: 2, smallBlind: 50, bigBlind: 100, durationSec: 300 },
  { level: 3, smallBlind: 75, bigBlind: 150, durationSec: 300 },
  { level: 4, smallBlind: 100, bigBlind: 200, durationSec: 300 },
  { level: 5, smallBlind: 150, bigBlind: 300, durationSec: 300 },
  { level: 6, smallBlind: 200, bigBlind: 400, durationSec: 300 },
  { level: 7, smallBlind: 300, bigBlind: 600, durationSec: 300 },
  { level: 8, smallBlind: 500, bigBlind: 1000, durationSec: 300 },
  { level: 9, smallBlind: 800, bigBlind: 1600, durationSec: 300 },
  { level: 10, smallBlind: 1200, bigBlind: 2400, durationSec: 300 },
  { level: 11, smallBlind: 2000, bigBlind: 4000, durationSec: 300 },
  { level: 12, smallBlind: 3000, bigBlind: 6000, durationSec: 300 },
  { level: 13, smallBlind: 5000, bigBlind: 10000, durationSec: 300 },
];

const DEFAULT_PAYOUTS = [50, 30, 20]; // 1st/2nd/3rd %
const SEATS_PER_TABLE = 6;
const REGISTRATION_LEAD_MS = 30 * 60 * 1000; // open reg 30 min before
const STARTING_COUNTDOWN_MS = 10_000; // brief delay between starting and dealing

export type TournamentBroadcaster = {
  emitToTournament: (
    tournamentId: string,
    event: string,
    payload: unknown,
  ) => void;
  emitToUser: (uid: string, event: string, payload: unknown) => void;
  emitGlobal: (event: string, payload: unknown) => void;
  startTurnTimer: (roomId: string, seconds: number) => void;
  clearTurnTimer: (roomId: string) => void;
  broadcastRoom: (roomId: string) => Promise<void>;
  sendPrivateCardsToRoom: (roomId: string) => void;
  scheduleBotTurnIfNeeded: (roomId: string) => void;
};

/**
 * Multi-Table Tournament service.
 * Owns tournament lifecycle: scheduling, registration, table seating,
 * blind progression, table balancing, payouts.
 *
 * Tournaments live in memory (multi-instance support requires Redis-backed
 * storage + distributed timer leader election — out of scope for MVP).
 */
export class TournamentService {
  private tournaments = new Map<string, Tournament>();
  private timers = new Map<string, NodeJS.Timeout[]>();
  private playerSubscriptions = new Map<string, Set<string>>(); // uid -> tournamentIds
  private bcaster: TournamentBroadcaster | null = null;
  private roomManager: RoomManager;

  constructor(roomManager: RoomManager) {
    this.roomManager = roomManager;
  }

  setBroadcaster(b: TournamentBroadcaster): void {
    this.bcaster = b;
  }

  // ─── Public read API ──────────────────────────────────────────

  listSummaries(): TournamentSummary[] {
    return Array.from(this.tournaments.values())
      .filter(
        (t) =>
          t.status !== TournamentStatus.Finished &&
          t.status !== TournamentStatus.Cancelled,
      )
      .map(toTournamentSummary)
      .sort((a, b) => a.scheduledStartAt - b.scheduledStartAt);
  }

  get(tournamentId: string): Tournament | undefined {
    return this.tournaments.get(tournamentId);
  }

  /** Get the tournament a player is in, if any */
  findPlayerTournament(uid: string): Tournament | undefined {
    for (const t of this.tournaments.values()) {
      if (t.players.some((p) => p.uid === uid && p.status !== "eliminated"))
        return t;
    }
    return undefined;
  }

  // ─── Subscription tracking ────────────────────────────────────

  subscribe(uid: string, tournamentId: string): void {
    let s = this.playerSubscriptions.get(uid);
    if (!s) {
      s = new Set();
      this.playerSubscriptions.set(uid, s);
    }
    s.add(tournamentId);
  }

  unsubscribe(uid: string, tournamentId: string): void {
    this.playerSubscriptions.get(uid)?.delete(tournamentId);
  }

  unsubscribeAll(uid: string): void {
    this.playerSubscriptions.delete(uid);
  }

  // ─── Seeding ──────────────────────────────────────────────────

  /**
   * Ensure a healthy roster of upcoming tournaments exists.
   * Called periodically and at startup.
   */
  seedDefaults(): void {
    // Keep exactly one upcoming/running tournament at a time.
    const hasActive = Array.from(this.tournaments.values()).some(
      (t) =>
        t.status !== TournamentStatus.Finished &&
        t.status !== TournamentStatus.Cancelled,
    );
    if (hasActive) return;

    const now = Date.now();
    const slotMs = 30 * 60 * 1000;
    const scheduledStartAt = Math.ceil((now + 5 * 60 * 1000) / slotMs) * slotMs;

    this.createTournament({
      name: "Daily Tournament",
      buyIn: 500,
      startingChips: 5000,
      minPlayers: 6,
      maxPlayers: 36,
      scheduledStartAt,
    });
  }

  createTournament(opts: {
    name: string;
    buyIn: number;
    startingChips: number;
    maxPlayers: number;
    minPlayers: number;
    scheduledStartAt: number;
  }): Tournament {
    const id = `t_${opts.scheduledStartAt}_${opts.buyIn}_${Math.random().toString(36).slice(2, 6)}`;
    const t: Tournament = {
      id,
      name: opts.name,
      buyIn: opts.buyIn,
      startingChips: opts.startingChips,
      maxPlayers: opts.maxPlayers,
      minPlayers: opts.minPlayers,
      seatsPerTable: SEATS_PER_TABLE,
      registrationOpenAt: Math.max(
        Date.now(),
        opts.scheduledStartAt - REGISTRATION_LEAD_MS,
      ),
      scheduledStartAt: opts.scheduledStartAt,
      blindStructure: DEFAULT_BLIND_STRUCTURE,
      payoutPercentages: DEFAULT_PAYOUTS,
      status:
        Date.now() >= opts.scheduledStartAt - REGISTRATION_LEAD_MS
          ? TournamentStatus.Registering
          : TournamentStatus.Scheduled,
      players: [],
      tableIds: [],
      currentBlindLevel: 0,
      blindLevelStartedAt: null,
      startedAt: null,
      finishedAt: null,
      prizePool: 0,
    };
    this.tournaments.set(id, t);
    this.scheduleLifecycleTimers(t);
    return t;
  }

  // ─── Registration ─────────────────────────────────────────────

  async register(opts: {
    tournamentId: string;
    uid: string;
    displayName: string;
    avatarIndex: number;
  }): Promise<{ success: boolean; error?: string; newBalance?: number }> {
    const t = this.tournaments.get(opts.tournamentId);
    if (!t) return { success: false, error: "Tournament not found" };

    if (
      t.status !== TournamentStatus.Scheduled &&
      t.status !== TournamentStatus.Registering
    ) {
      return { success: false, error: "Registration closed" };
    }
    if (t.players.length >= t.maxPlayers) {
      return { success: false, error: "Tournament full" };
    }
    if (t.players.some((p) => p.uid === opts.uid)) {
      return { success: false, error: "Already registered" };
    }
    if (this.findPlayerTournament(opts.uid)) {
      return { success: false, error: "Already in another tournament" };
    }

    let newBalance: number | undefined;
    if (t.buyIn > 0) {
      const result = await deductBuyIn(opts.uid, t.buyIn);
      if (!result.success) {
        return { success: false, error: result.error || "Insufficient chips" };
      }
      newBalance = result.newBalance;
    }

    const player: TournamentPlayer = {
      uid: opts.uid,
      displayName: opts.displayName,
      avatarIndex: opts.avatarIndex,
      registeredAt: Date.now(),
      status: "registered",
      currentTableId: null,
      finishPlace: null,
      prizeAwarded: 0,
    };
    t.players.push(player);
    t.prizePool += t.buyIn;

    this.subscribe(opts.uid, t.id);
    this.broadcastTournamentState(t);
    return { success: true, newBalance };
  }

  async unregister(
    tournamentId: string,
    uid: string,
  ): Promise<{ success: boolean; error?: string; refund?: number }> {
    const t = this.tournaments.get(tournamentId);
    if (!t) return { success: false, error: "Tournament not found" };
    if (
      t.status !== TournamentStatus.Scheduled &&
      t.status !== TournamentStatus.Registering
    ) {
      return { success: false, error: "Tournament already started" };
    }
    const idx = t.players.findIndex((p) => p.uid === uid);
    if (idx === -1) return { success: false, error: "Not registered" };

    t.players.splice(idx, 1);
    t.prizePool -= t.buyIn;

    let refund = 0;
    if (t.buyIn > 0) {
      await creditChips(uid, t.buyIn);
      refund = t.buyIn;
    }
    this.unsubscribe(uid, tournamentId);
    this.broadcastTournamentState(t);
    return { success: true, refund };
  }

  // ─── Lifecycle timers ─────────────────────────────────────────

  private scheduleLifecycleTimers(t: Tournament): void {
    const now = Date.now();
    const timers: NodeJS.Timeout[] = [];

    if (now < t.registrationOpenAt) {
      timers.push(
        setTimeout(() => {
          if (t.status === TournamentStatus.Scheduled) {
            t.status = TournamentStatus.Registering;
            this.broadcastTournamentState(t);
            this.bcaster?.emitGlobal("tournament:list_changed", {});
          }
        }, t.registrationOpenAt - now),
      );
    }

    timers.push(
      setTimeout(
        () => {
          this.attemptStart(t).catch((e) =>
            console.error(`[Tournament ${t.id}] start failed:`, e),
          );
        },
        Math.max(0, t.scheduledStartAt - now),
      ),
    );

    this.timers.set(t.id, timers);
  }

  private clearTimers(tournamentId: string): void {
    const timers = this.timers.get(tournamentId);
    if (timers) {
      for (const t of timers) clearTimeout(t);
      this.timers.delete(tournamentId);
    }
  }

  // ─── Start ────────────────────────────────────────────────────

  private async attemptStart(t: Tournament): Promise<void> {
    if (
      t.status !== TournamentStatus.Registering &&
      t.status !== TournamentStatus.Scheduled
    )
      return;

    if (t.players.length < t.minPlayers) {
      // Not enough players — refund and cancel
      t.status = TournamentStatus.Cancelled;
      for (const p of t.players) {
        if (t.buyIn > 0) await creditChips(p.uid, t.buyIn);
      }
      this.broadcastTournamentState(t);
      this.bcaster?.emitGlobal("tournament:list_changed", {});
      this.clearTimers(t.id);
      return;
    }

    t.status = TournamentStatus.Starting;
    this.broadcastTournamentState(t);
    this.bcaster?.emitGlobal("tournament:list_changed", {});

    setTimeout(() => {
      this.beginPlay(t).catch((e) =>
        console.error(`[Tournament ${t.id}] beginPlay failed:`, e),
      );
    }, STARTING_COUNTDOWN_MS);
  }

  private async beginPlay(t: Tournament): Promise<void> {
    t.status = TournamentStatus.Running;
    t.startedAt = Date.now();
    t.currentBlindLevel = 0;
    t.blindLevelStartedAt = Date.now();

    const tables = this.partitionPlayersIntoTables(t.players, t.seatsPerTable);
    for (const tablePlayers of tables) {
      const roomId = await this.createTableRoom(t, tablePlayers);
      t.tableIds.push(roomId);
      for (const tp of tablePlayers) {
        const player = t.players.find((p) => p.uid === tp.uid);
        if (player) {
          player.status = "playing";
          player.currentTableId = roomId;
        }
      }
      this.bcaster?.broadcastRoom(roomId);
      this.bcaster?.sendPrivateCardsToRoom(roomId);
      this.bcaster?.scheduleBotTurnIfNeeded(roomId);

      // Notify each player which table they're seated at
      for (const tp of tablePlayers) {
        if (!isBotUid(tp.uid)) {
          this.bcaster?.emitToUser(tp.uid, "tournament:seated", {
            tournamentId: t.id,
            roomId,
          });
        }
      }
    }

    this.scheduleBlindUp(t);
    this.broadcastTournamentState(t);
    this.bcaster?.emitToTournament(t.id, "tournament:started", {
      tournamentId: t.id,
      startedAt: t.startedAt,
    });
    this.bcaster?.emitGlobal("tournament:list_changed", {});
  }

  private partitionPlayersIntoTables(
    players: TournamentPlayer[],
    seatsPerTable: number,
  ): TournamentPlayer[][] {
    const total = players.length;
    const numTables = Math.max(1, Math.ceil(total / seatsPerTable));
    const tables: TournamentPlayer[][] = Array.from(
      { length: numTables },
      () => [],
    );
    // Round-robin distribute for fairness
    const shuffled = [...players].sort(() => Math.random() - 0.5);
    shuffled.forEach((p, i) => tables[i % numTables].push(p));
    return tables;
  }

  private async createTableRoom(
    t: Tournament,
    tablePlayers: TournamentPlayer[],
  ): Promise<string> {
    const blind = t.blindStructure[0];
    const initialPlayers: GamePlayer[] = tablePlayers.map((tp) => ({
      uid: tp.uid,
      displayName: tp.displayName,
      chips: t.startingChips,
      cards: [],
      hasFolded: false,
      currentBet: 0,
      totalContributed: 0,
      isReady: true,
      hasActed: false,
      lastAction: null,
      avatarIndex: tp.avatarIndex,
    }));

    const roomId = `MTT_${t.id.slice(2)}_${Math.random().toString(36).slice(2, 5).toUpperCase()}`;
    const host = tablePlayers[0];
    const room = createRoom({
      id: roomId,
      hostId: host.uid,
      hostName: host.displayName,
      hostAvatarIndex: host.avatarIndex,
      bigBlind: blind.bigBlind,
      smallBlind: blind.smallBlind,
      startingChips: t.startingChips,
      maxPlayers: t.seatsPerTable,
      gameType: "tournament",
      isPrivate: true,
      tournamentId: t.id,
      initialPlayers,
    });

    const started = startGame(room);
    await this.roomManager.setRoom(started);
    for (const p of initialPlayers) {
      await this.roomManager.setPlayerRoom(p.uid, roomId);
    }
    return roomId;
  }

  // ─── Blind progression ────────────────────────────────────────

  private scheduleBlindUp(t: Tournament): void {
    const level = t.blindStructure[t.currentBlindLevel];
    if (!level) return;
    const timeout = setTimeout(() => {
      this.advanceBlindLevel(t).catch((e) =>
        console.error(`[Tournament ${t.id}] advanceBlindLevel failed:`, e),
      );
    }, level.durationSec * 1000);
    const list = this.timers.get(t.id) ?? [];
    list.push(timeout);
    this.timers.set(t.id, list);
  }

  private async advanceBlindLevel(t: Tournament): Promise<void> {
    if (t.status !== TournamentStatus.Running) return;
    if (t.currentBlindLevel + 1 >= t.blindStructure.length) {
      // Stay at the highest level
      this.scheduleBlindUp(t);
      return;
    }
    t.currentBlindLevel += 1;
    t.blindLevelStartedAt = Date.now();
    const level = t.blindStructure[t.currentBlindLevel];

    // Apply new blinds to all active tables; takes effect on next hand
    for (const tableId of t.tableIds) {
      const room = await this.roomManager.getRoom(tableId);
      if (!room) continue;
      await this.roomManager.setRoom({
        ...room,
        bigBlind: level.bigBlind,
        smallBlind: level.smallBlind,
      });
      this.bcaster?.broadcastRoom(tableId);
    }

    this.bcaster?.emitToTournament(t.id, "tournament:blind_up", {
      tournamentId: t.id,
      level: level.level,
      smallBlind: level.smallBlind,
      bigBlind: level.bigBlind,
      blindLevelStartedAt: t.blindLevelStartedAt,
      durationSec: level.durationSec,
    });
    this.broadcastTournamentState(t);
    this.scheduleBlindUp(t);
  }

  // ─── Bust handling (called from gameEvents on showdown) ───────

  /**
   * Process the post-hand state of a tournament table:
   * mark eliminated players, check for tournament end, balance tables,
   * and either deal next hand or break the table.
   */
  async handlePostHand(roomId: string): Promise<void> {
    const room = await this.roomManager.getRoom(roomId);
    if (!room || !room.tournamentId) return;
    const t = this.tournaments.get(room.tournamentId);
    if (!t || t.status !== TournamentStatus.Running) return;

    // Mark eliminated players
    const newlyEliminated = room.players.filter((p) => p.chips <= 0);
    for (const p of newlyEliminated) {
      const tp = t.players.find((x) => x.uid === p.uid);
      if (!tp || tp.status === "eliminated") continue;
      const remaining = t.players.filter(
        (x) => x.status !== "eliminated",
      ).length;
      tp.status = "eliminated";
      tp.finishPlace = remaining;
      this.bcaster?.emitToUser(p.uid, "tournament:eliminated", {
        tournamentId: t.id,
        place: tp.finishPlace,
      });
    }

    // Check if tournament finished (≤1 player left across all tables)
    const stillIn = t.players.filter((p) => p.status !== "eliminated");
    if (stillIn.length <= 1) {
      if (stillIn.length === 1) {
        const winner = stillIn[0];
        winner.status = "eliminated";
        winner.finishPlace = 1;
      }
      await this.finalize(t);
      return;
    }

    // Remove busted players from the room and start a new hand or break table
    const updatedRoomPlayers = room.players.filter((p) => p.chips > 0);
    const updatedRoom: RoomState = {
      ...room,
      players: updatedRoomPlayers,
      eliminatedPlayers: [
        ...(room.eliminatedPlayers ?? []),
        ...newlyEliminated.map((p) => ({
          uid: p.uid,
          displayName: p.displayName,
        })),
      ],
    };
    await this.roomManager.setRoom(updatedRoom);

    // If only 1 left at this table, break it and rebalance
    if (updatedRoomPlayers.length <= 1) {
      await this.rebalanceAfterTableBreak(t, updatedRoom);
      return;
    }

    // Try to balance tables (move from largest to smallest)
    await this.balanceTables(t);

    // Refresh after balancing
    const refreshed = await this.roomManager.getRoom(roomId);
    if (!refreshed || refreshed.players.length < 2) return;

    const dealtRoom = newHand(refreshed);
    await this.roomManager.setRoom(dealtRoom);
    this.bcaster?.broadcastRoom(roomId);
    this.bcaster?.sendPrivateCardsToRoom(roomId);
    if (
      dealtRoom.currentTurnPlayerId &&
      dealtRoom.status === RoomStatus.Playing
    ) {
      this.bcaster?.startTurnTimer(roomId, dealtRoom.turnTimeLimit);
      this.bcaster?.scheduleBotTurnIfNeeded(roomId);
    }
  }

  private async rebalanceAfterTableBreak(
    t: Tournament,
    breakingRoom: RoomState,
  ): Promise<void> {
    // Move the surviving player(s) onto other active tables.
    const survivors = breakingRoom.players.filter((p) => p.chips > 0);

    // Drop the broken room from active list
    t.tableIds = t.tableIds.filter((id) => id !== breakingRoom.id);
    await this.roomManager.deleteRoom(breakingRoom.id);

    // If only one table remains and we're at final table size, just deal there
    for (const survivor of survivors) {
      const target = await this.pickTableForMove(t, breakingRoom.id);
      if (!target) continue;
      await this.movePlayerToTable(t, survivor, target);
    }

    // Re-deal each non-broken table that has 2+ players and isn't mid-hand
    for (const tableId of t.tableIds) {
      await this.dealNextIfReady(tableId);
    }
  }

  private async balanceTables(t: Tournament): Promise<void> {
    if (t.tableIds.length <= 1) return;
    // Compute per-table sizes
    const tableSizes: Array<{ id: string; size: number }> = [];
    for (const id of t.tableIds) {
      const r = await this.roomManager.getRoom(id);
      tableSizes.push({ id, size: r?.players.length ?? 0 });
    }
    tableSizes.sort((a, b) => b.size - a.size);

    while (true) {
      const biggest = tableSizes[0];
      const smallest = tableSizes[tableSizes.length - 1];
      if (biggest.size - smallest.size < 2) break;

      const fromRoom = await this.roomManager.getRoom(biggest.id);
      const toRoom = await this.roomManager.getRoom(smallest.id);
      if (!fromRoom || !toRoom) break;
      // Pick a non-active player to move (one not in the current hand)
      const movable = fromRoom.players.find(
        (p) => p.chips > 0 && p.uid !== fromRoom.currentTurnPlayerId,
      );
      if (!movable) break;

      await this.movePlayerToTable(t, movable, toRoom.id);
      biggest.size -= 1;
      smallest.size += 1;
      tableSizes.sort((a, b) => b.size - a.size);
    }

    // Final-table consolidation: if total active ≤ seatsPerTable, merge to one
    const totalActive = t.players.filter(
      (p) => p.status !== "eliminated",
    ).length;
    if (totalActive <= t.seatsPerTable && t.tableIds.length > 1) {
      await this.consolidateToFinalTable(t);
    }
  }

  private async consolidateToFinalTable(t: Tournament): Promise<void> {
    if (t.tableIds.length <= 1) return;
    const primary = t.tableIds[0];
    for (let i = 1; i < t.tableIds.length; i++) {
      const id = t.tableIds[i];
      const room = await this.roomManager.getRoom(id);
      if (!room) continue;
      for (const p of room.players) {
        await this.movePlayerToTable(t, p, primary);
      }
      await this.roomManager.deleteRoom(id);
    }
    t.tableIds = [primary];
  }

  private async pickTableForMove(
    t: Tournament,
    excludeId: string,
  ): Promise<string | null> {
    let bestId: string | null = null;
    let bestSize = Infinity;
    for (const id of t.tableIds) {
      if (id === excludeId) continue;
      const r = await this.roomManager.getRoom(id);
      const size = r?.players.length ?? 0;
      if (r && size < t.seatsPerTable && size < bestSize) {
        bestSize = size;
        bestId = id;
      }
    }
    return bestId;
  }

  private async movePlayerToTable(
    t: Tournament,
    player: GamePlayer,
    targetRoomId: string,
  ): Promise<void> {
    const sourceRoomId = await this.roomManager.getPlayerRoom(player.uid);
    if (sourceRoomId && sourceRoomId !== targetRoomId) {
      const src = await this.roomManager.getRoom(sourceRoomId);
      if (src) {
        await this.roomManager.setRoom({
          ...src,
          players: src.players.filter((p) => p.uid !== player.uid),
        });
      }
    }
    const dst = await this.roomManager.getRoom(targetRoomId);
    if (!dst) return;
    if (dst.players.some((p) => p.uid === player.uid)) return;
    const fresh: GamePlayer = {
      ...player,
      hasFolded: true,
      currentBet: 0,
      totalContributed: 0,
      hasActed: false,
      lastAction: null,
      cards: [],
      isReady: true,
    };
    await this.roomManager.setRoom({
      ...dst,
      players: [...dst.players, fresh],
    });
    await this.roomManager.setPlayerRoom(player.uid, targetRoomId);

    const tp = t.players.find((p) => p.uid === player.uid);
    if (tp) tp.currentTableId = targetRoomId;

    if (!isBotUid(player.uid)) {
      this.bcaster?.emitToUser(player.uid, "tournament:moved", {
        tournamentId: t.id,
        roomId: targetRoomId,
      });
    }
  }

  private async dealNextIfReady(roomId: string): Promise<void> {
    const room = await this.roomManager.getRoom(roomId);
    if (!room) return;
    if (room.players.length < 2) return;
    if (
      room.status === RoomStatus.Playing &&
      room.phase !== GamePhase.Showdown &&
      room.phase !== GamePhase.WaitingForPlayers
    )
      return;
    const dealt = newHand({
      ...room,
      status: RoomStatus.Finished,
      phase: GamePhase.Showdown,
    });
    await this.roomManager.setRoom(dealt);
    this.bcaster?.broadcastRoom(roomId);
    this.bcaster?.sendPrivateCardsToRoom(roomId);
    if (dealt.currentTurnPlayerId && dealt.status === RoomStatus.Playing) {
      this.bcaster?.startTurnTimer(roomId, dealt.turnTimeLimit);
      this.bcaster?.scheduleBotTurnIfNeeded(roomId);
    }
  }

  // ─── Finalization ─────────────────────────────────────────────

  private async finalize(t: Tournament): Promise<void> {
    t.status = TournamentStatus.Finished;
    t.finishedAt = Date.now();
    this.clearTimers(t.id);

    // Sort placements: lowest finishPlace number first
    const placements = [...t.players].sort(
      (a, b) => (a.finishPlace ?? 999) - (b.finishPlace ?? 999),
    );

    // Compute prize payouts
    const numPaid = Math.min(t.payoutPercentages.length, placements.length);
    for (let i = 0; i < placements.length; i++) {
      const p = placements[i];
      if (i < numPaid) {
        const pct = t.payoutPercentages[i] / 100;
        p.prizeAwarded = Math.floor(t.prizePool * pct);
      } else {
        p.prizeAwarded = 0;
      }
      if (p.prizeAwarded > 0 && !isBotUid(p.uid)) {
        await creditChips(p.uid, p.prizeAwarded);
      }
    }

    // ELO calculation (same approach as SNG)
    const placementOrder = placements.map((p) => ({ uid: p.uid, chips: 0 }));
    const ratings = await fetchRatings(placements.map((p) => p.uid));
    const eloChanges = calculateEloChanges(placementOrder, ratings);
    const sngPlacements: SngPlacement[] = placements.map((p, i) => {
      const change = eloChanges.get(p.uid) ?? {
        oldElo: 1000,
        newElo: 1000,
        delta: 0,
      };
      const ratingData = ratings.get(p.uid) ?? { elo: 1000, gamesPlayed: 0 };
      p.eloDelta = change.delta;
      p.newElo = change.newElo;
      return {
        uid: p.uid,
        displayName: p.displayName,
        place: i + 1,
        chips: p.prizeAwarded,
        oldElo: change.oldElo,
        newElo: change.newElo,
        eloDelta: change.delta,
        sngGamesPlayed: ratingData.gamesPlayed + 1,
      };
    });
    await updateEloInFirestore(sngPlacements);
    recordSngResult({
      roomId: `tournament:${t.id}`,
      placements: sngPlacements,
    });

    // Audit chip flow
    recordGameResult({
      roomId: `tournament:${t.id}`,
      gameType: "tournament",
      players: placements.map((p) => ({
        uid: p.uid,
        buyIn: t.buyIn,
        cashOut: p.prizeAwarded,
        netResult: p.prizeAwarded - t.buyIn,
      })),
      winnerIds: placements
        .filter((p) => p.finishPlace === 1)
        .map((p) => p.uid),
      winningHand: null,
    });

    // Broadcast results to all participants
    const resultsPayload = {
      tournamentId: t.id,
      placements: placements.map((p, i) => ({
        uid: p.uid,
        displayName: p.displayName,
        place: i + 1,
        prizeAwarded: p.prizeAwarded,
        eloDelta: p.eloDelta ?? 0,
        newElo: p.newElo ?? 1000,
      })),
    };
    this.bcaster?.emitToTournament(t.id, "tournament:finished", resultsPayload);
    for (const p of placements) {
      if (!isBotUid(p.uid)) {
        this.bcaster?.emitToUser(p.uid, "tournament:finished", resultsPayload);
      }
    }
    this.broadcastTournamentState(t);

    // Tear down all tables
    for (const id of t.tableIds) {
      this.bcaster?.clearTurnTimer(id);
      await this.roomManager.deleteRoom(id);
    }
    t.tableIds = [];

    this.bcaster?.emitGlobal("tournament:list_changed", {});

    // Drop subscriptions
    for (const p of t.players) {
      this.unsubscribe(p.uid, t.id);
    }

    console.log(
      `[Tournament ${t.id}] FINISHED: ${placements
        .map((p) => `${p.displayName}(#${p.finishPlace}, +${p.prizeAwarded})`)
        .join(", ")}`,
    );

    // Remove finished tournament after 5 minutes
    setTimeout(() => this.tournaments.delete(t.id), 5 * 60 * 1000);
  }

  // ─── Helpers ──────────────────────────────────────────────────

  private broadcastTournamentState(t: Tournament): void {
    this.bcaster?.emitToTournament(t.id, "tournament:state", t);
  }

  /**
   * Fill a starting tournament with bots (for testing and small tournaments).
   * Public so it can be invoked from the seed scheduler or admin tools.
   */
  fillWithBots(t: Tournament, count: number): void {
    if (
      t.status !== TournamentStatus.Scheduled &&
      t.status !== TournamentStatus.Registering
    )
      return;
    const remainingSlots = t.maxPlayers - t.players.length;
    const toAdd = Math.min(count, remainingSlots);
    if (toAdd <= 0) return;
    const existingNames = new Set(t.players.map((p) => p.displayName));
    const bots = generateBots(toAdd, t.startingChips, existingNames);
    for (const b of bots) {
      t.players.push({
        uid: b.uid,
        displayName: b.displayName,
        avatarIndex: b.avatarIndex,
        registeredAt: Date.now(),
        status: "registered",
        currentTableId: null,
        finishPlace: null,
        prizeAwarded: 0,
      });
    }
    this.broadcastTournamentState(t);
  }
}
