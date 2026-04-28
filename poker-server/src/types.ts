/** Represents a playing card */
export interface PlayingCard {
  rank: string;
  suit: string;
}

/** Game phases for Texas Hold'em */
export enum GamePhase {
  Preflop = "preflop",
  Flop = "flop",
  Turn = "turn",
  River = "river",
  Showdown = "showdown",
  WaitingForPlayers = "waiting_for_players",
}

/** Room status */
export enum RoomStatus {
  Waiting = "waiting",
  Playing = "playing",
  Finished = "finished",
}

/** Player in a game */
export interface GamePlayer {
  uid: string;
  displayName: string;
  chips: number;
  cards: PlayingCard[];
  hasFolded: boolean;
  currentBet: number;
  totalContributed: number;
  isReady: boolean;
  hasActed: boolean;
  lastAction: string | null;
  avatarIndex: number;
}

/** Server-side room state (full state, never sent directly to clients) */
export interface RoomState {
  id: string;
  hostId: string;
  players: GamePlayer[];
  maxPlayers: number;
  bigBlind: number;
  smallBlind: number;
  status: RoomStatus;
  phase: GamePhase;
  pot: number;
  currentBet: number;
  currentTurnPlayerId: string | null;
  dealerIndex: number;
  communityCards: PlayingCard[];
  deck: string[]; // "rank|suit" strings
  createdAt: number; // ms since epoch
  winnerId: string | null;
  winnerIds: string[];
  winningHandName: string | null;
  gameType: string; // cash, sitandgo, private, quickplay
  lastRaiseAmount: number;
  isPrivate: boolean;
  bbHasOption: boolean;
  turnStartTime: number | null;
  turnTimeLimit: number;
  isAllInRunout: boolean;
  defaultChips: number;
  buyIns: Record<string, number>;
  /** Players eliminated during SNG, in elimination order (first out first) */
  eliminatedPlayers: Array<{ uid: string; displayName: string }>;
  /** Tournament this room belongs to (set for MTT tables only) */
  tournamentId?: string;
}

/** Tournament status lifecycle */
export enum TournamentStatus {
  Scheduled = "scheduled", // created, registration not yet open
  Registering = "registering", // accepting registrations
  Starting = "starting", // brief countdown, building tables
  Running = "running", // tables live, blinds progressing
  Finished = "finished", // payouts done
  Cancelled = "cancelled", // not enough players
}

/** A single blind level in a tournament structure */
export interface BlindLevel {
  level: number; // 1-indexed
  smallBlind: number;
  bigBlind: number;
  durationSec: number;
}

/** A registered tournament player */
export interface TournamentPlayer {
  uid: string;
  displayName: string;
  avatarIndex: number;
  registeredAt: number;
  status: "registered" | "playing" | "eliminated";
  currentTableId: string | null;
  finishPlace: number | null; // set when busted or won
  prizeAwarded: number; // chips paid out at end
  eloDelta?: number;
  newElo?: number;
}

/** Server-side tournament state */
export interface Tournament {
  id: string;
  name: string;
  buyIn: number;
  startingChips: number;
  maxPlayers: number;
  minPlayers: number;
  seatsPerTable: number;
  registrationOpenAt: number;
  scheduledStartAt: number;
  blindStructure: BlindLevel[];
  payoutPercentages: number[];
  status: TournamentStatus;
  players: TournamentPlayer[];
  tableIds: string[];
  currentBlindLevel: number; // 0-indexed
  blindLevelStartedAt: number | null;
  startedAt: number | null;
  finishedAt: number | null;
  prizePool: number;
}

/** Compact tournament summary for lobby list */
export interface TournamentSummary {
  id: string;
  name: string;
  buyIn: number;
  startingChips: number;
  maxPlayers: number;
  minPlayers: number;
  registeredCount: number;
  prizePool: number;
  scheduledStartAt: number;
  status: TournamentStatus;
  paidPlaces: number;
  firstPlacePrize: number;
  playersRemaining: number;
}

export function toTournamentSummary(t: Tournament): TournamentSummary {
  const paidPlaces = t.payoutPercentages.length;
  const firstPct = t.payoutPercentages[0] ?? 0;
  const firstPlacePrize = Math.round((t.prizePool * firstPct) / 100);
  const playersRemaining = t.players.filter(
    (p) => p.status !== "eliminated",
  ).length;
  return {
    id: t.id,
    name: t.name,
    buyIn: t.buyIn,
    startingChips: t.startingChips,
    maxPlayers: t.maxPlayers,
    minPlayers: t.minPlayers,
    registeredCount: t.players.length,
    prizePool: t.prizePool,
    scheduledStartAt: t.scheduledStartAt,
    status: t.status,
    paidPlaces,
    firstPlacePrize,
    playersRemaining,
  };
}

/** Client-visible player state (cards hidden for opponents) */
export interface ClientPlayer {
  uid: string;
  displayName: string;
  chips: number;
  cardCount: number; // Number of cards (hidden)
  hasFolded: boolean;
  currentBet: number;
  totalContributed: number;
  isReady: boolean;
  hasActed: boolean;
  lastAction: string | null;
  avatarIndex: number;
}

/** State sent to each client (filtered - no deck, no opponent cards) */
export interface ClientGameState {
  id: string;
  hostId: string;
  players: ClientPlayer[];
  maxPlayers: number;
  bigBlind: number;
  smallBlind: number;
  status: string;
  phase: string;
  pot: number;
  currentBet: number;
  currentTurnPlayerId: string | null;
  dealerIndex: number;
  communityCards: PlayingCard[];
  createdAt: number;
  winnerId: string | null;
  winnerIds: string[];
  winningHandName: string | null;
  gameType: string;
  lastRaiseAmount: number;
  isPrivate: boolean;
  bbHasOption: boolean;
  turnStartTime: number | null;
  turnTimeLimit: number;
  isAllInRunout: boolean;
  defaultChips: number;
  tournamentId?: string;
}

/** Socket auth data attached after handshake */
export interface SocketAuth {
  uid: string;
  displayName: string;
}

/** Hand evaluation result */
export enum HandRank {
  HighCard = 0,
  OnePair = 1,
  TwoPair = 2,
  ThreeOfAKind = 3,
  Straight = 4,
  Flush = 5,
  FullHouse = 6,
  FourOfAKind = 7,
  StraightFlush = 8,
  RoyalFlush = 9,
}

export interface EvaluatedHand {
  rank: HandRank;
  tiebreakers: number[];
  description: string;
  winningCards: PlayingCard[];
}

/** Create a fresh player */
export function createPlayer(
  uid: string,
  displayName: string,
  chips: number,
  avatarIndex: number = 0,
): GamePlayer {
  return {
    uid,
    displayName,
    chips,
    cards: [],
    hasFolded: false,
    currentBet: 0,
    totalContributed: 0,
    isReady: false,
    hasActed: false,
    lastAction: null,
    avatarIndex,
  };
}

/** Convert a server player to client-visible player (hide cards) */
export function toClientPlayer(player: GamePlayer): ClientPlayer {
  return {
    uid: player.uid,
    displayName: player.displayName,
    chips: player.chips,
    cardCount: player.cards.length,
    hasFolded: player.hasFolded,
    currentBet: player.currentBet,
    totalContributed: player.totalContributed,
    isReady: player.isReady,
    hasActed: player.hasActed,
    lastAction: player.lastAction,
    avatarIndex: player.avatarIndex,
  };
}

/** Convert room state to client state (no deck, no opponent cards) */
export function toClientGameState(room: RoomState): ClientGameState {
  return {
    id: room.id,
    hostId: room.hostId,
    players: room.players.map(toClientPlayer),
    maxPlayers: room.maxPlayers,
    bigBlind: room.bigBlind,
    smallBlind: room.smallBlind,
    status: room.status,
    phase: room.phase,
    pot: room.pot,
    currentBet: room.currentBet,
    currentTurnPlayerId: room.currentTurnPlayerId,
    dealerIndex: room.dealerIndex,
    communityCards: room.communityCards,
    createdAt: room.createdAt,
    winnerId: room.winnerId,
    winnerIds: room.winnerIds,
    winningHandName: room.winningHandName,
    gameType: room.gameType,
    lastRaiseAmount: room.lastRaiseAmount,
    isPrivate: room.isPrivate,
    bbHasOption: room.bbHasOption,
    turnStartTime: room.turnStartTime,
    turnTimeLimit: room.turnTimeLimit,
    isAllInRunout: room.isAllInRunout,
    defaultChips: room.defaultChips,
    tournamentId: room.tournamentId,
  };
}
