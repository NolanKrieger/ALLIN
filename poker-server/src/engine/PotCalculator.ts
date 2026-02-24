import { GamePlayer, PlayingCard } from '../types';
import { determineWinners } from './HandEvaluator';

export interface SidePot {
  amount: number;
  eligibleUids: string[];
}

/** Calculate side pots when players are all-in for different amounts */
export function calculateSidePots(players: GamePlayer[]): SidePot[] {
  const contributors = players.filter(p => p.totalContributed > 0 || !p.hasFolded);
  if (contributors.length === 0) return [];

  const contributionAmounts = [...new Set(contributors.map(p => p.totalContributed))].sort((a, b) => a - b);

  const sidePots: SidePot[] = [];
  let previousLevel = 0;

  for (const level of contributionAmounts) {
    if (level <= previousLevel) continue;

    const levelContribution = level - previousLevel;
    const eligiblePlayers = contributors.filter(p => p.totalContributed >= level && !p.hasFolded);
    const allContributors = contributors.filter(p => p.totalContributed >= level);

    if (eligiblePlayers.length > 0) {
      const potAmount = levelContribution * allContributors.length;
      sidePots.push({
        amount: potAmount,
        eligibleUids: eligiblePlayers.map(p => p.uid),
      });
    }

    previousLevel = level;
  }

  return sidePots;
}

/** Distribute pot(s) to winners, handling side pots correctly. Returns updated players. */
export function distributePots(
  players: GamePlayer[],
  communityCards: PlayingCard[],
  totalPot: number,
): GamePlayer[] {
  const finalPlayers = players.map(p => ({ ...p }));
  const activePlayers = players.filter(p => !p.hasFolded);

  if (activePlayers.length === 1) {
    const winnerIdx = finalPlayers.findIndex(p => p.uid === activePlayers[0].uid);
    if (winnerIdx !== -1) {
      finalPlayers[winnerIdx] = { ...finalPlayers[winnerIdx], chips: finalPlayers[winnerIdx].chips + totalPot };
    }
    return finalPlayers;
  }

  const sidePots = calculateSidePots(players);

  if (sidePots.length === 0) {
    const winnerIndices = determineWinners(activePlayers, communityCards);
    if (winnerIndices.length === 0) return finalPlayers;

    const sharePerWinner = Math.floor(totalPot / winnerIndices.length);
    const remainder = totalPot % winnerIndices.length;

    for (let i = 0; i < winnerIndices.length; i++) {
      const winnerIdx = winnerIndices[i];
      const winnerId = activePlayers[winnerIdx].uid;
      const playerIdx = finalPlayers.findIndex(p => p.uid === winnerId);
      if (playerIdx !== -1) {
        const extra = i === 0 ? remainder : 0;
        finalPlayers[playerIdx] = { ...finalPlayers[playerIdx], chips: finalPlayers[playerIdx].chips + sharePerWinner + extra };
      }
    }
    return finalPlayers;
  }

  // Distribute each side pot
  for (const pot of sidePots) {
    const eligibleForThisPot = finalPlayers.filter(p => pot.eligibleUids.includes(p.uid));
    if (eligibleForThisPot.length === 0) continue;

    const winnerIndices = determineWinners(eligibleForThisPot, communityCards);
    if (winnerIndices.length === 0) continue;

    const winAmount = Math.floor(pot.amount / winnerIndices.length);
    const potRemainder = pot.amount % winnerIndices.length;

    for (let i = 0; i < winnerIndices.length; i++) {
      const winnerIdx = winnerIndices[i];
      const winnerId = eligibleForThisPot[winnerIdx].uid;
      const playerIdx = finalPlayers.findIndex(p => p.uid === winnerId);
      if (playerIdx !== -1) {
        const extra = i === 0 ? potRemainder : 0;
        finalPlayers[playerIdx] = { ...finalPlayers[playerIdx], chips: finalPlayers[playerIdx].chips + winAmount + extra };
      }
    }
  }

  return finalPlayers;
}
