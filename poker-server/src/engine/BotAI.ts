import { RoomState, GamePlayer } from '../types';

export const BOT_NAMES = [
  'RoboBluff', 'ChipBot', 'AceAI', 'PokerDroid', 'CardShark', 'BetBot',
  'FoldMaster', 'AllInAI', 'RiverBot', 'FlopKing', 'TurnPro', 'BlindRaider',
];

export function isBot(uid: string): boolean {
  return uid.startsWith('bot_');
}

export interface BotDecision {
  action: string;
  raiseAmount?: number;
}

/** Simple bot AI - decides an action based on game state */
export function decideBotAction(room: RoomState, botUid: string): BotDecision {
  const bot = room.players.find(p => p.uid === botUid);
  if (!bot) return { action: 'fold' };

  const highestBet = room.currentBet;
  const callAmount = highestBet - bot.currentBet;
  const canCheck = callAmount === 0;
  const potSize = room.pot;

  if (canCheck) {
    const roll = Math.random();
    if (roll < 0.50) {
      return { action: 'check' };
    } else if (roll < 0.85) {
      const raiseMultiplier = Math.random() * 2.5 + 0.5;
      const raiseAmount = Math.max(room.bigBlind, Math.min(bot.chips, Math.floor(potSize * raiseMultiplier)));
      return { action: 'raise', raiseAmount: highestBet + raiseAmount };
    } else {
      return { action: 'fold' };
    }
  }

  // Must call or fold
  const chipRatio = callAmount / bot.chips;

  if (callAmount > bot.chips) {
    return Math.random() < 0.60 ? { action: 'call' } : { action: 'fold' };
  } else if (chipRatio > 0.3) {
    const roll = Math.random();
    if (roll < 0.25) return { action: 'call' };
    if (roll < 0.35) {
      const raiseAmount = Math.max(room.bigBlind, Math.min(bot.chips, Math.floor(callAmount * (Math.random() * 1.5 + 1.5))));
      return { action: 'raise', raiseAmount: highestBet + raiseAmount };
    }
    return { action: 'fold' };
  } else {
    const potOdds = callAmount / (potSize + callAmount);
    if (potOdds > 0.4) {
      const roll = Math.random();
      if (roll < 0.35) return { action: 'call' };
      if (roll < 0.50) {
        const ra = Math.max(room.bigBlind, Math.min(bot.chips, Math.floor(potSize * (Math.random() * 1.5 + 0.8))));
        return { action: 'raise', raiseAmount: highestBet + ra };
      }
      return { action: 'fold' };
    } else {
      const roll = Math.random();
      if (roll < 0.55) return { action: 'call' };
      if (roll < 0.85) {
        const ra = Math.max(room.bigBlind, Math.min(bot.chips, Math.floor(potSize * (Math.random() * 2 + 0.8))));
        return { action: 'raise', raiseAmount: highestBet + ra };
      }
      return { action: 'fold' };
    }
  }
}

/** Generate unique bot players to fill a room */
export function generateBots(count: number, startingChips: number, existingNames: Set<string>): GamePlayer[] {
  const bots: GamePlayer[] = [];
  const usedNames = new Set(existingNames);

  for (let i = 0; i < count; i++) {
    let botName: string;
    let attempts = 0;
    do {
      botName = BOT_NAMES[Math.floor(Math.random() * BOT_NAMES.length)];
      if (usedNames.has(botName)) {
        botName = `${botName}${Math.floor(Math.random() * 99) + 1}`;
      }
      attempts++;
    } while (usedNames.has(botName) && attempts < 20);

    usedNames.add(botName);
    const botId = `bot_${Date.now()}_${i}`;

    bots.push({
      uid: botId,
      displayName: botName,
      chips: startingChips,
      cards: [],
      hasFolded: false,
      currentBet: 0,
      totalContributed: 0,
      isReady: true,
      hasActed: false,
      lastAction: null,
      avatarIndex: 0,
    });
  }

  return bots;
}
