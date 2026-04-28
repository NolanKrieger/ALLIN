import {
  GamePlayer,
  GamePhase,
  RoomState,
  RoomStatus,
  PlayingCard,
} from "../types";
import { createShuffledDeck, parseCard } from "./Deck";
import { evaluateBestHand, determineWinners } from "./HandEvaluator";
import { distributePots } from "./PotCalculator";

/**
 * Core poker game engine. All game logic runs here on the server.
 * Ported from game_action_service.dart + game_flow_service.dart.
 */

/** Start a game: shuffle, deal, post blinds, set first to act */
export function startGame(room: RoomState): RoomState {
  // Guard against starting a game already in progress
  if (
    room.status === RoomStatus.Playing &&
    room.phase !== GamePhase.WaitingForPlayers
  ) {
    return room;
  }

  const deck = createShuffledDeck();
  const numPlayers = room.players.length;

  // Deal 2 cards to each player
  const updatedPlayers: GamePlayer[] = room.players.map((p) => {
    const card1 = parseCard(deck.pop()!);
    const card2 = parseCard(deck.pop()!);
    return {
      ...p,
      cards: [card1, card2],
      hasFolded: false,
      hasActed: false,
      currentBet: 0,
      totalContributed: 0,
      lastAction: null,
    };
  });

  const dealerIndex = Math.floor(Math.random() * numPlayers);
  const isHeadsUp = numPlayers === 2;
  const sbIndex = isHeadsUp ? dealerIndex : (dealerIndex + 1) % numPlayers;
  const bbIndex = isHeadsUp
    ? (dealerIndex + 1) % numPlayers
    : (dealerIndex + 2) % numPlayers;

  // Post blinds
  const sbAmount = Math.min(room.smallBlind, updatedPlayers[sbIndex].chips);
  updatedPlayers[sbIndex] = {
    ...updatedPlayers[sbIndex],
    chips: updatedPlayers[sbIndex].chips - sbAmount,
    currentBet: sbAmount,
    totalContributed: sbAmount,
  };

  const bbAmount = Math.min(room.bigBlind, updatedPlayers[bbIndex].chips);
  updatedPlayers[bbIndex] = {
    ...updatedPlayers[bbIndex],
    chips: updatedPlayers[bbIndex].chips - bbAmount,
    currentBet: bbAmount,
    totalContributed: bbAmount,
  };

  const pot = sbAmount + bbAmount;
  const firstToAct = isHeadsUp ? dealerIndex : (dealerIndex + 3) % numPlayers;

  return {
    ...room,
    status: RoomStatus.Playing,
    phase: GamePhase.Preflop,
    players: updatedPlayers,
    deck,
    communityCards: [],
    pot,
    currentBet: room.bigBlind,
    dealerIndex,
    currentTurnPlayerId: updatedPlayers[firstToAct].uid,
    turnStartTime: Date.now(),
    lastRaiseAmount: room.bigBlind,
    bbHasOption: true,
    isAllInRunout: false,
    winnerId: null,
    winnerIds: [],
    winningHandName: null,
  };
}

/** Start a new hand after showdown */
export function newHand(room: RoomState): RoomState {
  // Only start new hand from showdown/finished
  if (
    room.phase !== GamePhase.Showdown &&
    room.status !== RoomStatus.Finished
  ) {
    return room;
  }

  // Track eliminated players (chips = 0) before removing them
  const newlyEliminated = room.players
    .filter((p) => p.chips <= 0)
    .map((p) => ({ uid: p.uid, displayName: p.displayName }));
  const eliminatedPlayers = [
    ...(room.eliminatedPlayers ?? []),
    ...newlyEliminated,
  ];

  // Remove eliminated players
  let players = room.players.filter((p) => p.chips > 0);
  if (players.length < 2) {
    return {
      ...room,
      players,
      status: RoomStatus.Finished,
      phase: GamePhase.Showdown,
      eliminatedPlayers,
    };
  }

  const deck = createShuffledDeck();
  const numPlayers = players.length;

  // Rotate dealer
  const oldDealerIdx = Math.min(room.dealerIndex, room.players.length - 1);
  let newDealerIndex = 0;
  for (let i = 1; i <= room.players.length; i++) {
    const candidateIdx = (oldDealerIdx + i) % room.players.length;
    const candidateUid = room.players[candidateIdx].uid;
    const newIdx = players.findIndex((p) => p.uid === candidateUid);
    if (newIdx !== -1) {
      newDealerIndex = newIdx;
      break;
    }
  }

  const isHeadsUp = numPlayers === 2;
  const sbIndex = isHeadsUp
    ? newDealerIndex
    : (newDealerIndex + 1) % numPlayers;
  const bbIndex = isHeadsUp
    ? (newDealerIndex + 1) % numPlayers
    : (newDealerIndex + 2) % numPlayers;

  // Post blinds
  const sbAmount = Math.min(room.smallBlind, players[sbIndex].chips);
  players[sbIndex] = {
    ...players[sbIndex],
    chips: players[sbIndex].chips - sbAmount,
    currentBet: sbAmount,
    totalContributed: sbAmount,
  };

  const bbAmount = Math.min(room.bigBlind, players[bbIndex].chips);
  players[bbIndex] = {
    ...players[bbIndex],
    chips: players[bbIndex].chips - bbAmount,
    currentBet: bbAmount,
    totalContributed: bbAmount,
  };

  const pot = sbAmount + bbAmount;

  // Deal cards and reset player state
  const updatedPlayers: GamePlayer[] = players.map((p, i) => {
    const card1 = parseCard(deck.pop()!);
    const card2 = parseCard(deck.pop()!);
    const base: GamePlayer = {
      ...p,
      cards: [card1, card2],
      hasFolded: false,
      hasActed: false,
      lastAction: null,
    };
    // Only SB and BB keep their bet/contributed from above
    if (i !== sbIndex && i !== bbIndex) {
      return { ...base, currentBet: 0, totalContributed: 0 };
    }
    return base;
  });

  const firstToAct = isHeadsUp
    ? newDealerIndex
    : (newDealerIndex + 3) % numPlayers;

  return {
    ...room,
    status: RoomStatus.Playing,
    phase: GamePhase.Preflop,
    players: updatedPlayers,
    deck,
    communityCards: [],
    pot,
    currentBet: room.bigBlind,
    dealerIndex: newDealerIndex,
    currentTurnPlayerId: updatedPlayers[firstToAct].uid,
    turnStartTime: Date.now(),
    lastRaiseAmount: room.bigBlind,
    bbHasOption: true,
    isAllInRunout: false,
    winnerId: null,
    winnerIds: [],
    winningHandName: null,
    eliminatedPlayers,
  };
}

/** Process a player action (fold, check, call, raise, allin) */
export function processAction(
  room: RoomState,
  actorUid: string,
  action: string,
  raiseAmount?: number,
): RoomState {
  const playerIndex = room.players.findIndex((p) => p.uid === actorUid);
  if (playerIndex === -1) return room;

  if (room.currentTurnPlayerId !== actorUid) return room;

  const player = room.players[playerIndex];
  let updatedPlayers = room.players.map((p) => ({ ...p }));
  let pot = room.pot;
  let currentBet = room.currentBet;
  let lastRaiseAmount = room.lastRaiseAmount;

  updatedPlayers[playerIndex] = {
    ...updatedPlayers[playerIndex],
    hasActed: true,
  };

  switch (action) {
    case "fold":
      updatedPlayers[playerIndex] = {
        ...updatedPlayers[playerIndex],
        hasFolded: true,
        lastAction: "FOLD",
      };
      break;

    case "check":
      if (currentBet > player.currentBet) {
        return room; // Can't check, must call
      }
      updatedPlayers[playerIndex] = {
        ...updatedPlayers[playerIndex],
        lastAction: "CHECK",
      };
      break;

    case "call": {
      let callAmount = currentBet - player.currentBet;
      let label = "CALL";
      if (callAmount > player.chips) {
        callAmount = player.chips;
        label = "ALL-IN";
      }
      updatedPlayers[playerIndex] = {
        ...updatedPlayers[playerIndex],
        chips: player.chips - callAmount,
        currentBet: player.currentBet + callAmount,
        totalContributed: player.totalContributed + callAmount,
        lastAction: label,
      };
      pot += callAmount;
      break;
    }

    case "raise": {
      const totalBet = raiseAmount ?? currentBet + lastRaiseAmount;

      // Guard against negative or non-finite raise amounts
      if (!Number.isFinite(totalBet) || totalBet < 0) return room;

      const raiseBy = totalBet - currentBet;
      const addAmount = totalBet - player.currentBet;

      if (addAmount > player.chips) return room; // Not enough chips
      if (addAmount < 0) return room; // Raise must increase the bet

      let label = "RAISE";
      if (addAmount === player.chips) label = "ALL-IN";

      updatedPlayers[playerIndex] = {
        ...updatedPlayers[playerIndex],
        chips: player.chips - addAmount,
        currentBet: totalBet,
        totalContributed: player.totalContributed + addAmount,
        lastAction: label,
      };
      pot += addAmount;
      lastRaiseAmount = raiseBy;
      currentBet = totalBet;

      // Reset hasActed for all other active players
      updatedPlayers = updatedPlayers.map((p) => {
        if (p.uid !== actorUid && !p.hasFolded) {
          return { ...p, hasActed: false };
        }
        return p;
      });
      break;
    }

    case "allin": {
      const allInAmount = player.chips;
      const newTotalBet = player.currentBet + allInAmount;
      pot += allInAmount;
      updatedPlayers[playerIndex] = {
        ...updatedPlayers[playerIndex],
        currentBet: newTotalBet,
        chips: 0,
        totalContributed: player.totalContributed + allInAmount,
        lastAction: "ALL-IN",
      };

      if (newTotalBet > currentBet) {
        const raiseBy = newTotalBet - currentBet;
        if (raiseBy >= lastRaiseAmount) {
          lastRaiseAmount = raiseBy;
        }
        // Reset hasActed for other players who can respond
        updatedPlayers = updatedPlayers.map((p) => {
          if (p.uid !== actorUid && !p.hasFolded && p.chips > 0) {
            return { ...p, hasActed: false };
          }
          return p;
        });
        currentBet = newTotalBet;
      }
      break;
    }
  }

  // Ensure actor is marked as acted
  const actorIdx = updatedPlayers.findIndex((p) => p.uid === actorUid);
  if (actorIdx !== -1) {
    updatedPlayers[actorIdx] = { ...updatedPlayers[actorIdx], hasActed: true };
  }

  // Process post-action state
  return processPostAction(
    {
      ...room,
      players: updatedPlayers,
      pot,
      currentBet,
      lastRaiseAmount,
    },
    playerIndex,
  );
}

/** Process state after an action (check winners, advance phase, etc.) */
function processPostAction(room: RoomState, actorIndex: number): RoomState {
  const { players, pot, currentBet, lastRaiseAmount } = room;

  // Check if only one player remains
  const activePlayers = players.filter((p) => !p.hasFolded);
  if (activePlayers.length === 1) {
    const winnerIdx = players.findIndex((p) => !p.hasFolded);
    const updatedPlayers = players.map((p) => ({ ...p }));
    updatedPlayers[winnerIdx] = {
      ...updatedPlayers[winnerIdx],
      chips: updatedPlayers[winnerIdx].chips + pot,
    };
    return {
      ...room,
      players: updatedPlayers,
      pot: 0,
      status: RoomStatus.Finished,
      phase: GamePhase.Showdown,
      winnerId: updatedPlayers[winnerIdx].uid,
      winnerIds: [updatedPlayers[winnerIdx].uid],
    };
  }

  // Find next player
  let nextPlayerIndex = (actorIndex + 1) % players.length;
  let loopCount = 0;
  while (
    (players[nextPlayerIndex].hasFolded ||
      players[nextPlayerIndex].chips === 0) &&
    loopCount < players.length
  ) {
    nextPlayerIndex = (nextPlayerIndex + 1) % players.length;
    loopCount++;
  }

  // Check BB option
  let bbOptionUsed = true;
  if (room.phase === GamePhase.Preflop) {
    bbOptionUsed = !room.bbHasOption;
    if (room.bbHasOption) {
      const numPlayers = players.length;
      const isHeadsUp = numPlayers === 2;
      const bbIndex = isHeadsUp
        ? (room.dealerIndex + 1) % numPlayers
        : (room.dealerIndex + 2) % numPlayers;

      const actorUid = players[actorIndex].uid;
      if (actorUid === players[bbIndex].uid) {
        bbOptionUsed = true;
      } else if (
        ["raise", "allin"].includes(
          players[actorIndex].lastAction === "ALL-IN"
            ? "allin"
            : players[actorIndex].lastAction?.toLowerCase() || "",
        )
      ) {
        bbOptionUsed = true;
      }
      // Check via actual action label
      const lastAct = players[actorIndex].lastAction;
      if (lastAct === "RAISE" || lastAct === "ALL-IN") {
        bbOptionUsed = true;
      }
    }
  }

  // Players who can still make betting decisions
  const playersWhoCanAct = players.filter((p) => !p.hasFolded && p.chips > 0);
  const playersNeedingToRespond = playersWhoCanAct.filter(
    (p) => !p.hasActed || p.currentBet < currentBet,
  );

  // Check for all-in showdown (deal to board)
  if (playersNeedingToRespond.length === 0 && activePlayers.length >= 2) {
    if (playersWhoCanAct.length <= 1) {
      return dealToShowdown(room);
    }
  }

  // Check if betting round is complete
  const allPlayersActed = playersWhoCanAct.every((p) => p.hasActed);
  const allBetsEqual = playersWhoCanAct.every(
    (p) => p.currentBet === currentBet,
  );
  const isPreflop = room.phase === GamePhase.Preflop;
  const bettingComplete =
    allPlayersActed && allBetsEqual && (isPreflop ? bbOptionUsed : true);

  if (bettingComplete) {
    return advancePhase(room);
  }

  // Not done yet - update turn
  return {
    ...room,
    currentTurnPlayerId: players[nextPlayerIndex].uid,
    turnStartTime: Date.now(),
    bbHasOption: !bbOptionUsed,
  };
}

/** Deal remaining community cards and go to showdown (all-in runout) */
export function dealToShowdown(room: RoomState): RoomState {
  const deck = [...room.deck];
  let communityCards = [...room.communityCards];
  let currentPhase = room.phase;

  const players = room.players.map((p) => ({
    ...p,
    currentBet: 0,
    hasActed: true,
    lastAction: p.chips === 0 && !p.hasFolded ? "ALL-IN" : p.lastAction,
  }));

  // Deal flop if needed
  if (currentPhase === GamePhase.Preflop && deck.length >= 4) {
    deck.pop(); // burn
    for (let i = 0; i < 3; i++) {
      const card = parseCard(deck.pop()!);
      communityCards.push(card);
    }
    currentPhase = GamePhase.Flop;
  }

  // Deal turn if needed
  if (currentPhase === GamePhase.Flop && deck.length >= 2) {
    deck.pop(); // burn
    communityCards.push(parseCard(deck.pop()!));
    currentPhase = GamePhase.Turn;
  }

  // Deal river if needed
  if (currentPhase === GamePhase.Turn && deck.length >= 2) {
    deck.pop(); // burn
    communityCards.push(parseCard(deck.pop()!));
    currentPhase = GamePhase.River;
  }

  // Showdown
  const activePlayers = room.players.filter((p) => !p.hasFolded);
  const finalPlayers = distributePots(room.players, communityCards, room.pot);
  const winnerIndices = determineWinners(activePlayers, communityCards);
  if (winnerIndices.length === 0 && activePlayers.length > 0)
    winnerIndices.push(0);

  const firstWinner = activePlayers[winnerIndices[0]];
  const winningHand = evaluateBestHand(firstWinner.cards, communityCards);
  const winnerUids = winnerIndices.map((i) => activePlayers[i].uid);

  return {
    ...room,
    players: finalPlayers,
    communityCards,
    deck,
    phase: GamePhase.Showdown,
    pot: 0,
    currentBet: 0,
    lastRaiseAmount: 0,
    status: RoomStatus.Finished,
    winnerId: winnerUids[0] || null,
    winnerIds: winnerUids,
    winningHandName: winningHand.description,
    isAllInRunout: false,
  };
}

/** Advance to next betting phase */
function advancePhase(room: RoomState): RoomState {
  const deck = [...room.deck];
  const communityCards = [...room.communityCards];
  const currentPhase = room.phase;

  let updatedPlayers = room.players.map((p) => ({
    ...p,
    currentBet: 0,
    hasActed: false,
    lastAction: null,
  }));

  let nextPhase: GamePhase;

  switch (currentPhase) {
    case GamePhase.Preflop:
      if (deck.length < 4) return room;
      deck.pop(); // burn
      for (let i = 0; i < 3; i++) {
        communityCards.push(parseCard(deck.pop()!));
      }
      nextPhase = GamePhase.Flop;
      break;

    case GamePhase.Flop:
      if (deck.length < 2) return room;
      deck.pop(); // burn
      communityCards.push(parseCard(deck.pop()!));
      nextPhase = GamePhase.Turn;
      break;

    case GamePhase.Turn:
      if (deck.length < 2) return room;
      deck.pop(); // burn
      communityCards.push(parseCard(deck.pop()!));
      nextPhase = GamePhase.River;
      break;

    case GamePhase.River: {
      // Go to showdown
      const activePlayers = updatedPlayers.filter((p) => !p.hasFolded);
      const finalPlayers = distributePots(
        updatedPlayers,
        communityCards,
        room.pot,
      );
      const winnerIndices = determineWinners(activePlayers, communityCards);
      if (winnerIndices.length === 0 && activePlayers.length > 0)
        winnerIndices.push(0);

      const firstWinner = activePlayers[winnerIndices[0]];
      const winningHand = evaluateBestHand(firstWinner.cards, communityCards);
      const winnerUids = winnerIndices.map((i) => activePlayers[i].uid);

      return {
        ...room,
        players: finalPlayers,
        communityCards,
        deck,
        phase: GamePhase.Showdown,
        pot: 0,
        currentBet: 0,
        lastRaiseAmount: 0,
        status: RoomStatus.Finished,
        winnerId: winnerUids[0] || null,
        winnerIds: winnerUids,
        winningHandName: winningHand.description,
      };
    }

    default:
      nextPhase = currentPhase;
  }

  // Find first to act for new phase
  const firstToActIdx = getFirstToActIndex(
    { ...room, phase: nextPhase },
    updatedPlayers,
  );

  return {
    ...room,
    players: updatedPlayers,
    communityCards,
    deck,
    phase: nextPhase,
    currentBet: 0,
    lastRaiseAmount: room.bigBlind,
    currentTurnPlayerId: updatedPlayers[firstToActIdx].uid,
    turnStartTime: Date.now(),
    bbHasOption: false,
  };
}

/** Get the index of the first player to act in a phase */
function getFirstToActIndex(room: RoomState, players: GamePlayer[]): number {
  const numPlayers = players.length;
  const isHeadsUp = numPlayers === 2;

  let firstToAct: number;
  if (room.phase === GamePhase.Preflop) {
    firstToAct = isHeadsUp
      ? room.dealerIndex
      : (room.dealerIndex + 3) % numPlayers;
  } else {
    firstToAct = (room.dealerIndex + 1) % numPlayers;
  }

  let loopCount = 0;
  while (
    (players[firstToAct].hasFolded || players[firstToAct].chips === 0) &&
    loopCount < numPlayers
  ) {
    firstToAct = (firstToAct + 1) % numPlayers;
    loopCount++;
  }

  return firstToAct;
}

/** Handle auto-fold for timed-out player */
export function handleTurnTimeout(room: RoomState): RoomState {
  if (room.status !== RoomStatus.Playing) return room;

  const currentPlayerId = room.currentTurnPlayerId;
  if (!currentPlayerId) return room;

  const playerIndex = room.players.findIndex((p) => p.uid === currentPlayerId);
  if (playerIndex === -1) {
    // Player gone, find next
    const canAct = room.players.filter((p) => !p.hasFolded && p.chips > 0);
    if (canAct.length > 0) {
      return {
        ...room,
        currentTurnPlayerId: canAct[0].uid,
        turnStartTime: Date.now(),
      };
    }
    return room;
  }

  const player = room.players[playerIndex];
  if (player.hasActed) return room; // Stale timeout

  // Fold the player
  const updatedPlayers = room.players.map((p) => ({ ...p }));
  updatedPlayers[playerIndex] = {
    ...updatedPlayers[playerIndex],
    hasFolded: true,
    hasActed: true,
    lastAction: "FOLD",
  };

  const activePlayers = updatedPlayers.filter((p) => !p.hasFolded);

  if (activePlayers.length === 1) {
    const winner = activePlayers[0];
    const winnerIdx = updatedPlayers.findIndex((p) => p.uid === winner.uid);
    updatedPlayers[winnerIdx] = {
      ...updatedPlayers[winnerIdx],
      chips: updatedPlayers[winnerIdx].chips + room.pot,
    };

    return {
      ...room,
      players: updatedPlayers,
      pot: 0,
      status: RoomStatus.Finished,
      phase: GamePhase.Showdown,
      winnerId: winner.uid,
      winnerIds: [winner.uid],
    };
  }

  // Find next player
  let nextPlayerIndex = (playerIndex + 1) % updatedPlayers.length;
  let loopCount = 0;
  while (
    (updatedPlayers[nextPlayerIndex].hasFolded ||
      updatedPlayers[nextPlayerIndex].chips === 0) &&
    loopCount < updatedPlayers.length
  ) {
    nextPlayerIndex = (nextPlayerIndex + 1) % updatedPlayers.length;
    loopCount++;
  }

  // Check if betting round is complete
  const playersWhoCanAct = updatedPlayers.filter(
    (p) => !p.hasFolded && p.chips > 0,
  );
  const allActed = playersWhoCanAct.every((p) => p.hasActed);
  const allBetsEqual = playersWhoCanAct.every(
    (p) => p.currentBet === room.currentBet,
  );

  if (allActed && allBetsEqual) {
    return advancePhaseAfterTimeout({ ...room, players: updatedPlayers });
  }

  return {
    ...room,
    players: updatedPlayers,
    currentTurnPlayerId: updatedPlayers[nextPlayerIndex].uid,
    turnStartTime: Date.now(),
  };
}

/** Advance phase after a timeout fold completes a betting round */
function advancePhaseAfterTimeout(room: RoomState): RoomState {
  const deck = [...room.deck];
  let communityCards = [...room.communityCards];
  const phase = room.phase;
  const activePlayers = room.players.filter((p) => !p.hasFolded);
  const playersWhoCanAct = room.players.filter(
    (p) => !p.hasFolded && p.chips > 0,
  );

  let updatedPlayers = room.players.map((p) => ({
    ...p,
    currentBet: 0,
    hasActed: false,
    lastAction: null,
  }));

  if (
    phase === GamePhase.River ||
    (playersWhoCanAct.length <= 1 && activePlayers.length >= 2)
  ) {
    // Deal remaining cards for all-in showdown
    if (communityCards.length < 5 && playersWhoCanAct.length <= 1) {
      while (communityCards.length < 3 && deck.length >= 4) {
        deck.pop(); // burn
        for (let i = 0; i < 3; i++) {
          communityCards.push(parseCard(deck.pop()!));
        }
      }
      while (communityCards.length < 5 && deck.length >= 2) {
        deck.pop(); // burn
        communityCards.push(parseCard(deck.pop()!));
      }
    }

    const finalPlayers = distributePots(room.players, communityCards, room.pot);
    const winnerIndices = determineWinners(activePlayers, communityCards);
    if (winnerIndices.length === 0 && activePlayers.length > 0)
      winnerIndices.push(0);

    let winningHandName: string | null = null;
    let winnerUids: string[] = [];
    if (winnerIndices.length > 0) {
      const firstWinner = activePlayers[winnerIndices[0]];
      const winningHand = evaluateBestHand(firstWinner.cards, communityCards);
      winningHandName = winningHand.description;
      winnerUids = winnerIndices.map((i) => activePlayers[i].uid);
    }

    return {
      ...room,
      players: finalPlayers,
      communityCards,
      deck,
      pot: 0,
      currentBet: 0,
      status: RoomStatus.Finished,
      phase: GamePhase.Showdown,
      winnerId: winnerUids[0] || null,
      winnerIds: winnerUids,
      winningHandName,
    };
  }

  // Advance to next phase
  let nextPhase: GamePhase = phase;
  if (phase === GamePhase.Preflop && deck.length >= 4) {
    deck.pop(); // burn
    for (let i = 0; i < 3; i++) communityCards.push(parseCard(deck.pop()!));
    nextPhase = GamePhase.Flop;
  } else if (phase === GamePhase.Flop && deck.length >= 2) {
    deck.pop(); // burn
    communityCards.push(parseCard(deck.pop()!));
    nextPhase = GamePhase.Turn;
  } else if (phase === GamePhase.Turn && deck.length >= 2) {
    deck.pop(); // burn
    communityCards.push(parseCard(deck.pop()!));
    nextPhase = GamePhase.River;
  }

  // Find first to act post-flop
  const numP = updatedPlayers.length;
  let firstToAct = (room.dealerIndex + 1) % numP;
  let loop2 = 0;
  while (
    (updatedPlayers[firstToAct].hasFolded ||
      updatedPlayers[firstToAct].chips === 0) &&
    loop2 < numP
  ) {
    firstToAct = (firstToAct + 1) % numP;
    loop2++;
  }

  return {
    ...room,
    players: updatedPlayers,
    communityCards,
    deck,
    phase: nextPhase,
    currentBet: 0,
    lastRaiseAmount: room.bigBlind,
    currentTurnPlayerId: updatedPlayers[firstToAct].uid,
    turnStartTime: Date.now(),
    bbHasOption: false,
  };
}

/** Handle player leaving mid-game */
export function handlePlayerLeave(
  room: RoomState,
  leavingUid: string,
): RoomState {
  const leavingPlayer = room.players.find((p) => p.uid === leavingUid);
  if (!leavingPlayer) return room;

  const wasCurrentTurn = room.currentTurnPlayerId === leavingUid;
  const isSitAndGo = room.gameType === "sitandgo";
  const isTournament = !!room.tournamentId;
  const forfeitedChips = isSitAndGo || isTournament ? leavingPlayer.chips : 0;

  const updatedPlayers = room.players.filter((p) => p.uid !== leavingUid);

  if (updatedPlayers.length === 0) {
    return { ...room, players: [], status: RoomStatus.Finished };
  }

  const newHostId =
    room.hostId === leavingUid ? updatedPlayers[0].uid : room.hostId;

  // If game in progress and 1 player remains, they win
  if (room.status === RoomStatus.Playing && updatedPlayers.length === 1) {
    const winner = updatedPlayers[0];
    const totalWinnings = room.pot + forfeitedChips;
    return {
      ...room,
      players: [{ ...winner, chips: winner.chips + totalWinnings }],
      hostId: newHostId,
      status: RoomStatus.Finished,
      phase: GamePhase.Showdown,
      pot: 0,
      winnerId: winner.uid,
      winnerIds: [winner.uid],
      winningHandName: "Opponent Left",
    };
  }

  // Game in progress with 2+ remaining
  if (room.status === RoomStatus.Playing && updatedPlayers.length >= 2) {
    let result: RoomState = {
      ...room,
      players: updatedPlayers,
      hostId: newHostId,
      pot: room.pot + forfeitedChips,
    };

    if (wasCurrentTurn) {
      const oldIndex = room.players.findIndex((p) => p.uid === leavingUid);
      let nextIndex = oldIndex % updatedPlayers.length;
      let lc = 0;
      while (
        (updatedPlayers[nextIndex].hasFolded ||
          updatedPlayers[nextIndex].chips === 0) &&
        lc < updatedPlayers.length
      ) {
        nextIndex = (nextIndex + 1) % updatedPlayers.length;
        lc++;
      }
      result = {
        ...result,
        currentTurnPlayerId: updatedPlayers[nextIndex].uid,
        turnStartTime: Date.now(),
      };
    }

    return result;
  }

  // Waiting or other status
  return {
    ...room,
    players: updatedPlayers,
    hostId: newHostId,
  };
}
