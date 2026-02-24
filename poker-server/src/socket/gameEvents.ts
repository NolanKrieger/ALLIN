import { Socket } from 'socket.io';
import { getSocketAuth } from '../auth/tokenVerifier';
import { RoomManager } from '../rooms/RoomManager';
import { getClientState, getPlayerCards, getShowdownCards } from '../rooms/Room';
import { processAction, newHand, startGame } from '../engine/GameEngine';
import { isBot, decideBotAction } from '../engine/BotAI';
import { RoomStatus, GamePhase, RoomState } from '../types';
import { checkRateLimit } from '../middleware/RateLimiter';
import { isValidAction, isValidRaiseAmount, isValidRoomId } from '../middleware/Validator';
import { handleSngCompletion } from '../services/EloService';
import { creditChips } from '../services/ChipService';

/**
 * Register game action event handlers.
 */
export function registerGameEvents(
  socket: Socket,
  roomManager: RoomManager,
  broadcastRoomFn: (roomId: string) => void,
  startTimerFn: (roomId: string, seconds: number) => void,
  clearTimerFn: (roomId: string) => void,
): void {
  const auth = getSocketAuth(socket);

  // Player action (fold, check, call, raise, allin)
  socket.on('game:action', (data: {
    roomId: string;
    action: string;
    raiseAmount?: number;
  }, callback?: (res: any) => void) => {
    // Rate limit check
    if (!checkRateLimit(socket.id, 'game:action')) {
      if (callback) callback({ success: false, error: 'Rate limited - slow down' });
      return;
    }

    // Input validation
    if (!isValidRoomId(data.roomId)) {
      if (callback) callback({ success: false, error: 'Invalid room ID' });
      return;
    }

    if (!isValidAction(data.action)) {
      if (callback) callback({ success: false, error: 'Invalid action' });
      return;
    }

    if (data.action === 'raise' && data.raiseAmount !== undefined && !isValidRaiseAmount(data.raiseAmount)) {
      if (callback) callback({ success: false, error: 'Invalid raise amount' });
      return;
    }

    const room = roomManager.getRoom(data.roomId);
    if (!room) {
      if (callback) callback({ success: false, error: 'Room not found' });
      return;
    }

    // Validate room membership - player must actually be in this room
    if (!room.players.some(p => p.uid === auth.uid)) {
      if (callback) callback({ success: false, error: 'Not in this room' });
      return;
    }

    if (room.currentTurnPlayerId !== auth.uid) {
      if (callback) callback({ success: false, error: 'Not your turn' });
      return;
    }

    const updated = processAction(room, auth.uid, data.action, data.raiseAmount);
    roomManager.setRoom(updated);

    // Broadcast the new state
    broadcastRoomFn(data.roomId);

    // Handle showdown - send all cards
    if (updated.phase === GamePhase.Showdown || updated.status === RoomStatus.Finished) {
      clearTimerFn(data.roomId);
      sendShowdownCards(socket, data.roomId, updated);
      checkAndHandleSngCompletion(socket, data.roomId, updated);
    } else if (updated.currentTurnPlayerId) {
      // Start timer for next player
      startTimerFn(data.roomId, updated.turnTimeLimit);

      // If next player is a bot, trigger bot action after delay
      if (isBot(updated.currentTurnPlayerId)) {
        scheduleBotAction(socket, data.roomId, updated.currentTurnPlayerId, roomManager, broadcastRoomFn, startTimerFn, clearTimerFn);
      }
    }

    if (callback) callback({ success: true });
  });

  // New hand
  socket.on('game:new_hand', (data: { roomId: string }, callback?: (res: any) => void) => {
    if (!isValidRoomId(data.roomId)) {
      if (callback) callback({ success: false, error: 'Invalid room ID' });
      return;
    }

    const room = roomManager.getRoom(data.roomId);
    if (!room) {
      if (callback) callback({ success: false, error: 'Room not found' });
      return;
    }

    // Only the host can start a new hand
    if (room.hostId !== auth.uid) {
      if (callback) callback({ success: false, error: 'Only the host can start a new hand' });
      return;
    }

    const updated = newHand(room);
    roomManager.setRoom(updated);

    // Broadcast state and private cards
    broadcastRoomFn(data.roomId);
    sendPrivateCardsToAll(socket, data.roomId, updated);

    // Start timer
    if (updated.currentTurnPlayerId && updated.status === RoomStatus.Playing) {
      startTimerFn(data.roomId, updated.turnTimeLimit);

      if (isBot(updated.currentTurnPlayerId)) {
        scheduleBotAction(socket, data.roomId, updated.currentTurnPlayerId, roomManager, broadcastRoomFn, startTimerFn, clearTimerFn);
      }
    }

    if (callback) callback({ success: true });
  });
}

/** Schedule a bot action with random delay */
function scheduleBotAction(
  socket: Socket,
  roomId: string,
  botUid: string,
  roomManager: RoomManager,
  broadcastRoomFn: (roomId: string) => void,
  startTimerFn: (roomId: string, seconds: number) => void,
  clearTimerFn: (roomId: string) => void,
): void {
  const delay = Math.floor(Math.random() * 3000) + 1000; // 1-4 seconds

  setTimeout(() => {
    const room = roomManager.getRoom(roomId);
    if (!room) return;
    if (room.currentTurnPlayerId !== botUid) return;

    const decision = decideBotAction(room, botUid);
    const updated = processAction(room, botUid, decision.action, decision.raiseAmount);
    roomManager.setRoom(updated);
    broadcastRoomFn(roomId);

    if (updated.phase === GamePhase.Showdown || updated.status === RoomStatus.Finished) {
      clearTimerFn(roomId);
      sendShowdownCards(socket, roomId, updated);
      checkAndHandleSngCompletion(socket, roomId, updated);
    } else if (updated.currentTurnPlayerId) {
      startTimerFn(roomId, updated.turnTimeLimit);

      if (isBot(updated.currentTurnPlayerId)) {
        scheduleBotAction(socket, roomId, updated.currentTurnPlayerId, roomManager, broadcastRoomFn, startTimerFn, clearTimerFn);
      }
    }
  }, delay);
}

/** Send showdown cards to all players in a room */
function sendShowdownCards(socket: Socket, roomId: string, room: RoomState): void {
  const showdownCards = getShowdownCards(room);
  const io = socket.nsp;
  io.to(roomId).emit('game:showdown', showdownCards);
}

/** Check if a sit-and-go tournament just ended and handle ELO + results */
function checkAndHandleSngCompletion(socket: Socket, roomId: string, room: RoomState): void {
  if (room.gameType !== 'sitandgo') return;
  if (room.status !== RoomStatus.Finished) return;

  const playersWithChips = room.players.filter(p => p.chips > 0);
  if (playersWithChips.length > 1) return;

  // Fire async SNG completion (non-blocking)
  handleSngCompletion(room).then(result => {
    if (!result) return;

    // Credit the winner's chips to their Firestore balance
    const winner = playersWithChips[0];
    if (winner && !isBot(winner.uid)) {
      creditChips(winner.uid, winner.chips).catch(e => {
        console.error(`[SNG] Failed to credit winner chips:`, e);
      });
    }

    // Build results payload
    const resultsPayload = {
      roomId,
      placements: result.placements.map(p => ({
        uid: p.uid,
        displayName: p.displayName,
        place: p.place,
        chips: p.chips,
        oldElo: p.oldElo,
        newElo: p.newElo,
        eloDelta: p.eloDelta,
      })),
    };

    // Emit to all players currently in the room
    const io = socket.nsp;
    io.to(roomId).emit('sng:results', resultsPayload);

    // Also emit to eliminated players who left the room but are still connected
    const eliminatedUids = new Set((room.eliminatedPlayers ?? []).map(ep => ep.uid));
    if (eliminatedUids.size > 0) {
      for (const [, s] of io.sockets) {
        const sAuth = (s.data as any)?.auth;
        if (sAuth?.uid && eliminatedUids.has(sAuth.uid)) {
          s.emit('sng:results', resultsPayload);
        }
      }
    }
  }).catch(e => {
    console.error(`[SNG] handleSngCompletion error for room ${roomId}:`, e);
  });
}

/** Send private cards to all players */
function sendPrivateCardsToAll(socket: Socket, roomId: string, room: RoomState): void {
  const io = socket.nsp;
  const socketsInRoom = io.adapter.rooms.get(roomId);
  if (!socketsInRoom) return;

  for (const socketId of socketsInRoom) {
    const s = io.sockets.get(socketId);
    if (!s) continue;
    const sAuth = (s.data as any).auth;
    if (!sAuth) continue;

    const cards = getPlayerCards(room, sAuth.uid);
    if (cards.length > 0) {
      s.emit('game:your_cards', cards);
    }
  }
}
