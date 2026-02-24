import crypto from 'crypto';

const RANKS = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];
const SUITS = ['\u2660', '\u2665', '\u2666', '\u2663']; // spade, heart, diamond, club

/**
 * Create and shuffle a standard 52-card deck using crypto-secure randomness.
 * Cards are stored as "rank|suit" strings matching the Dart client format.
 * Uses Fisher-Yates shuffle with crypto.randomBytes for security.
 */
export function createShuffledDeck(): string[] {
  const deck: string[] = [];

  for (const suit of SUITS) {
    for (const rank of RANKS) {
      deck.push(`${rank}|${suit}`);
    }
  }

  // Fisher-Yates shuffle with crypto-secure random
  for (let i = deck.length - 1; i > 0; i--) {
    const randomBytes = crypto.randomBytes(4);
    const j = randomBytes.readUInt32BE(0) % (i + 1);
    [deck[i], deck[j]] = [deck[j], deck[i]];
  }

  return deck;
}

/**
 * Parse a deck card string "rank|suit" into { rank, suit }
 */
export function parseCard(cardStr: string): { rank: string; suit: string } {
  const parts = cardStr.split('|');
  return { rank: parts[0], suit: parts[1] };
}
