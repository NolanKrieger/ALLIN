// --- Ranked Mode Bracket Definitions ---

export interface RankBracket {
  name: string;
  minElo: number;
  maxElo: number;       // Infinity for top tier
  chipBonus: number;    // 1st place bonus; 2nd gets 60%, 3rd gets 30%, rest get 0
}

export const RANK_BRACKETS: RankBracket[] = [
  { name: 'Bronze',    minElo: 0,    maxElo: 999,      chipBonus: 50 },
  { name: 'Silver',    minElo: 1000, maxElo: 1299,     chipBonus: 100 },
  { name: 'Gold',      minElo: 1300, maxElo: 1599,     chipBonus: 250 },
  { name: 'Platinum',  minElo: 1600, maxElo: 1899,     chipBonus: 500 },
  { name: 'Diamond',   minElo: 1900, maxElo: 2199,     chipBonus: 1000 },
  { name: 'Champion',  minElo: 2200, maxElo: 2499,     chipBonus: 2000 },
  { name: 'Legend',    minElo: 2500, maxElo: Infinity,  chipBonus: 5000 },
];

/** Get the bracket for a given ELO rating */
export function getBracket(elo: number): RankBracket {
  for (const bracket of RANK_BRACKETS) {
    if (elo >= bracket.minElo && elo <= bracket.maxElo) {
      return bracket;
    }
  }
  return RANK_BRACKETS[0]; // Fallback to Bronze
}

/**
 * Get chip bonuses for each placement in a ranked game.
 * Returns array indexed by placement (0=1st): [100%, 60%, 30%, 0, 0, ...]
 */
export function getChipBonuses(bracket: RankBracket, playerCount: number): number[] {
  const bonuses: number[] = [];
  for (let i = 0; i < playerCount; i++) {
    if (i === 0) {
      bonuses.push(bracket.chipBonus);
    } else if (i === 1) {
      bonuses.push(Math.round(bracket.chipBonus * 0.6));
    } else if (i === 2) {
      bonuses.push(Math.round(bracket.chipBonus * 0.3));
    } else {
      bonuses.push(0);
    }
  }
  return bonuses;
}
