import { PlayingCard, HandRank, EvaluatedHand, GamePlayer } from '../types';

/** Card rank values (Ace = 14) */
function getRankValue(rank: string): number {
  switch (rank) {
    case 'A': return 14;
    case 'K': return 13;
    case 'Q': return 12;
    case 'J': return 11;
    case '10': return 10;
    case '9': return 9;
    case '8': return 8;
    case '7': return 7;
    case '6': return 6;
    case '5': return 5;
    case '4': return 4;
    case '3': return 3;
    case '2': return 2;
    default: return 0;
  }
}

/** Convert rank value to name */
function rankName(rank: number): string {
  switch (rank) {
    case 14: return 'Ace';
    case 13: return 'King';
    case 12: return 'Queen';
    case 11: return 'Jack';
    case 10: return 'Ten';
    case 9: return 'Nine';
    case 8: return 'Eight';
    case 7: return 'Seven';
    case 6: return 'Six';
    case 5: return 'Five';
    case 4: return 'Four';
    case 3: return 'Three';
    case 2: return 'Two';
    default: return `${rank}`;
  }
}

/** Check if ranks form a straight (assumes sorted descending) */
function isStraight(ranks: number[]): boolean {
  for (let i = 0; i < ranks.length - 1; i++) {
    if (ranks[i] - ranks[i + 1] !== 1) return false;
  }
  return true;
}

/** Check for A-2-3-4-5 straight (wheel) */
function isLowStraight(ranks: number[]): boolean {
  const sorted = [...ranks].sort((a, b) => a - b);
  return sorted[0] === 2 && sorted[1] === 3 && sorted[2] === 4 && sorted[3] === 5 && sorted[4] === 14;
}

/** Generate all combinations of size k from a list */
function getCombinations<T>(items: T[], k: number): T[][] {
  const result: T[][] = [];
  const helper = (start: number, current: T[]) => {
    if (current.length === k) {
      result.push([...current]);
      return;
    }
    for (let i = start; i < items.length; i++) {
      current.push(items[i]);
      helper(i + 1, current);
      current.pop();
    }
  };
  helper(0, []);
  return result;
}

/** Evaluate exactly 5 cards */
function evaluateFiveCards(cards: PlayingCard[]): EvaluatedHand {
  const ranks = cards.map(c => getRankValue(c.rank)).sort((a, b) => b - a);
  const suits = cards.map(c => c.suit);

  const isFlushResult = new Set(suits).size === 1;
  const isStraightResult = isStraight(ranks);
  const isLowStraightResult = isLowStraight(ranks);

  // Count ranks
  const rankCounts = new Map<number, number>();
  for (const r of ranks) {
    rankCounts.set(r, (rankCounts.get(r) || 0) + 1);
  }
  const counts = [...rankCounts.values()].sort((a, b) => b - a);

  // Royal Flush
  if (isFlushResult && isStraightResult && ranks[0] === 14 && ranks[1] === 13) {
    return { rank: HandRank.RoyalFlush, tiebreakers: [14], description: 'Royal Flush', winningCards: [] };
  }

  // Straight Flush
  if (isFlushResult && (isStraightResult || isLowStraightResult)) {
    const highCard = isLowStraightResult ? 5 : ranks[0];
    return { rank: HandRank.StraightFlush, tiebreakers: [highCard], description: `Straight Flush, ${rankName(highCard)} high`, winningCards: [] };
  }

  // Four of a Kind
  if (counts[0] === 4) {
    const quadRank = [...rankCounts.entries()].find(([, v]) => v === 4)![0];
    const kicker = [...rankCounts.entries()].find(([, v]) => v === 1)![0];
    return { rank: HandRank.FourOfAKind, tiebreakers: [quadRank, kicker], description: `Four of a Kind, ${rankName(quadRank)}s`, winningCards: [] };
  }

  // Full House
  if (counts[0] === 3 && counts[1] === 2) {
    const tripRank = [...rankCounts.entries()].find(([, v]) => v === 3)![0];
    const pairRank = [...rankCounts.entries()].find(([, v]) => v === 2)![0];
    return { rank: HandRank.FullHouse, tiebreakers: [tripRank, pairRank], description: `Full House, ${rankName(tripRank)}s full of ${rankName(pairRank)}s`, winningCards: [] };
  }

  // Flush
  if (isFlushResult) {
    return { rank: HandRank.Flush, tiebreakers: ranks, description: `Flush, ${rankName(ranks[0])} high`, winningCards: [] };
  }

  // Straight
  if (isStraightResult || isLowStraightResult) {
    const highCard = isLowStraightResult ? 5 : ranks[0];
    return { rank: HandRank.Straight, tiebreakers: [highCard], description: `Straight, ${rankName(highCard)} high`, winningCards: [] };
  }

  // Three of a Kind
  if (counts[0] === 3) {
    const tripRank = [...rankCounts.entries()].find(([, v]) => v === 3)![0];
    const kickers = [...rankCounts.entries()].filter(([, v]) => v === 1).map(([k]) => k).sort((a, b) => b - a);
    return { rank: HandRank.ThreeOfAKind, tiebreakers: [tripRank, ...kickers], description: `Three of a Kind, ${rankName(tripRank)}s`, winningCards: [] };
  }

  // Two Pair
  if (counts[0] === 2 && counts[1] === 2) {
    const pairs = [...rankCounts.entries()].filter(([, v]) => v === 2).map(([k]) => k).sort((a, b) => b - a);
    const kicker = [...rankCounts.entries()].find(([, v]) => v === 1)![0];
    return { rank: HandRank.TwoPair, tiebreakers: [...pairs, kicker], description: `Two Pair, ${rankName(pairs[0])}s and ${rankName(pairs[1])}s`, winningCards: [] };
  }

  // One Pair
  if (counts[0] === 2) {
    const pairRank = [...rankCounts.entries()].find(([, v]) => v === 2)![0];
    const kickers = [...rankCounts.entries()].filter(([, v]) => v === 1).map(([k]) => k).sort((a, b) => b - a);
    return { rank: HandRank.OnePair, tiebreakers: [pairRank, ...kickers], description: `Pair of ${rankName(pairRank)}s`, winningCards: [] };
  }

  // High Card
  return { rank: HandRank.HighCard, tiebreakers: ranks, description: `${rankName(ranks[0])} high`, winningCards: [] };
}

/** Compare two evaluated hands. Returns positive if a wins, negative if b wins, 0 if tie */
export function compareHands(a: EvaluatedHand, b: EvaluatedHand): number {
  if (a.rank !== b.rank) return a.rank - b.rank;
  for (let i = 0; i < Math.min(a.tiebreakers.length, b.tiebreakers.length); i++) {
    if (a.tiebreakers[i] !== b.tiebreakers[i]) return a.tiebreakers[i] - b.tiebreakers[i];
  }
  return 0;
}

/** Get the best 5-card hand from hole cards + community cards */
export function evaluateBestHand(holeCards: PlayingCard[], communityCards: PlayingCard[]): EvaluatedHand {
  const allCards = [...holeCards, ...communityCards];
  const combinations = getCombinations(allCards, 5);

  let bestHand: EvaluatedHand | null = null;
  let bestCombo: PlayingCard[] = [];

  for (const combo of combinations) {
    const hand = evaluateFiveCards(combo);
    if (bestHand === null || compareHands(hand, bestHand) > 0) {
      bestHand = hand;
      bestCombo = combo;
    }
  }

  return {
    rank: bestHand!.rank,
    tiebreakers: bestHand!.tiebreakers,
    description: bestHand!.description,
    winningCards: bestCombo,
  };
}

/** Determine winner(s) from a list of players. Returns indices of winners. */
export function determineWinners(players: GamePlayer[], communityCards: PlayingCard[]): number[] {
  const activeHands = new Map<number, EvaluatedHand>();

  for (let i = 0; i < players.length; i++) {
    if (!players[i].hasFolded && players[i].cards.length > 0) {
      activeHands.set(i, evaluateBestHand(players[i].cards, communityCards));
    }
  }

  if (activeHands.size === 0) return [];

  let bestHand: EvaluatedHand | null = null;
  for (const hand of activeHands.values()) {
    if (bestHand === null || compareHands(hand, bestHand) > 0) {
      bestHand = hand;
    }
  }

  const winners: number[] = [];
  for (const [idx, hand] of activeHands.entries()) {
    if (compareHands(hand, bestHand!) === 0) {
      winners.push(idx);
    }
  }

  return winners;
}
