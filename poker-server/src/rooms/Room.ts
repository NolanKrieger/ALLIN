import {
  RoomState,
  RoomStatus,
  GamePhase,
  GamePlayer,
  ClientGameState,
  toClientGameState,
  PlayingCard,
} from "../types";

/** Create a fresh room state */
export function createRoom(opts: {
  id: string;
  hostId: string;
  hostName: string;
  hostAvatarIndex?: number;
  bigBlind?: number;
  smallBlind?: number;
  startingChips?: number;
  maxPlayers?: number;
  gameType?: string;
  isPrivate?: boolean;
  turnTimeLimit?: number;
  tournamentId?: string;
  initialPlayers?: GamePlayer[];
}): RoomState {
  const bigBlind = opts.bigBlind ?? 100;
  const smallBlind = opts.smallBlind ?? Math.floor(bigBlind / 2);
  const startingChips = opts.startingChips ?? 1000;
  const players: GamePlayer[] = opts.initialPlayers ?? [
    {
      uid: opts.hostId,
      displayName: opts.hostName,
      chips: startingChips,
      cards: [],
      hasFolded: false,
      currentBet: 0,
      totalContributed: 0,
      isReady: false,
      hasActed: false,
      lastAction: null,
      avatarIndex: opts.hostAvatarIndex ?? 0,
    },
  ];
  const buyIns: Record<string, number> = {};
  for (const p of players) buyIns[p.uid] = p.chips;
  return {
    id: opts.id,
    hostId: opts.hostId,
    players,
    maxPlayers: opts.maxPlayers ?? 6,
    bigBlind,
    smallBlind,
    status: RoomStatus.Waiting,
    phase: GamePhase.WaitingForPlayers,
    pot: 0,
    currentBet: 0,
    currentTurnPlayerId: null,
    dealerIndex: 0,
    communityCards: [],
    deck: [],
    createdAt: Date.now(),
    winnerId: null,
    winnerIds: [],
    winningHandName: null,
    gameType: opts.gameType ?? "cash",
    lastRaiseAmount: 0,
    isPrivate: opts.isPrivate ?? false,
    bbHasOption: true,
    turnStartTime: null,
    turnTimeLimit: opts.turnTimeLimit ?? 10,
    isAllInRunout: false,
    defaultChips: startingChips,
    buyIns,
    eliminatedPlayers: [],
    tournamentId: opts.tournamentId,
  };
}

/** Get filtered client state for a specific player (their cards only) */
export function getClientState(room: RoomState): ClientGameState {
  return toClientGameState(room);
}

/** Get a player's private cards */
export function getPlayerCards(room: RoomState, uid: string): PlayingCard[] {
  const player = room.players.find((p) => p.uid === uid);
  return player?.cards ?? [];
}

/** Get all players' cards (for showdown) */
export function getShowdownCards(
  room: RoomState,
): Array<{ uid: string; cards: PlayingCard[] }> {
  return room.players
    .filter((p) => !p.hasFolded && p.cards.length > 0)
    .map((p) => ({ uid: p.uid, cards: p.cards }));
}
