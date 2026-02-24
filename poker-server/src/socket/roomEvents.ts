import { Socket } from 'socket.io';
import { getSocketAuth } from '../auth/tokenVerifier';
import { RoomManager } from '../rooms/RoomManager';
import { createRoom as createRoomState, getClientState, getPlayerCards } from '../rooms/Room';
import { startGame } from '../engine/GameEngine';
import { generateBots, isBot } from '../engine/BotAI';
import { RoomStatus, GamePlayer } from '../types';
import { deductBuyIn, creditChips, getBalance, recordGameResult } from '../services/ChipService';
import { checkRateLimit } from '../middleware/RateLimiter';
import { validateRoomCreation, isValidRoomId } from '../middleware/Validator';

/**
 * Register room-related socket event handlers.
 */
export function registerRoomEvents(
  socket: Socket,
  roomManager: RoomManager,
  broadcastRoomFn: (roomId: string) => void,
  startTimerFn: (roomId: string, seconds: number) => void,
): void {
  const auth = getSocketAuth(socket);

  // Create a room
  socket.on('room:create', async (data: {
    bigBlind?: number;
    startingChips?: number;
    maxPlayers?: number;
    gameType?: string;
    isPrivate?: boolean;
    avatarIndex?: number;
  }, callback?: (res: any) => void) => {
    // Rate limit check
    if (!checkRateLimit(socket.id, 'room:create')) {
      if (callback) callback({ success: false, error: 'Rate limited - slow down' });
      return;
    }

    // Validate room creation parameters
    const validation = validateRoomCreation(data);
    if (!validation.valid) {
      if (callback) callback({ success: false, error: validation.error });
      return;
    }

    // Leave current room first
    const currentRoomId = roomManager.getPlayerRoom(auth.uid);
    if (currentRoomId) {
      socket.leave(currentRoomId);
      roomManager.removePlayerRoom(auth.uid);
    }

    const startingChips = data.startingChips ?? 1000;

    // Validate and deduct buy-in
    const buyInResult = await deductBuyIn(auth.uid, startingChips);
    if (!buyInResult.success) {
      if (callback) callback({ success: false, error: buyInResult.error || 'Insufficient chips' });
      return;
    }

    const roomId = data.isPrivate
      ? `PRIV_${roomManager.generateRoomPin()}`
      : roomManager.generateRoomId();

    const room = createRoomState({
      id: roomId,
      hostId: auth.uid,
      hostName: auth.displayName,
      hostAvatarIndex: data.avatarIndex,
      bigBlind: data.bigBlind,
      startingChips,
      maxPlayers: data.maxPlayers,
      gameType: data.gameType,
      isPrivate: data.isPrivate,
    });

    roomManager.setRoom(room);
    roomManager.setPlayerRoom(auth.uid, roomId);
    socket.join(roomId);

    const clientState = getClientState(room);
    socket.emit('game:state', clientState);

    // Send updated balance to client
    if (buyInResult.newBalance !== undefined) {
      socket.emit('balance:update', { balance: buyInResult.newBalance });
    }

    if (callback) callback({
      success: true,
      roomId,
      pin: data.isPrivate ? roomId.replace('PRIV_', '') : undefined,
      newBalance: buyInResult.newBalance,
    });
  });

  // Join a room
  socket.on('room:join', async (data: {
    roomId: string;
    startingChips?: number;
    avatarIndex?: number;
  }, callback?: (res: any) => void) => {
    // Rate limit check
    if (!checkRateLimit(socket.id, 'room:join')) {
      if (callback) callback({ success: false, error: 'Rate limited - slow down' });
      return;
    }

    if (!isValidRoomId(data.roomId)) {
      if (callback) callback({ success: false, error: 'Invalid room ID' });
      return;
    }

    const room = roomManager.getRoom(data.roomId);
    if (!room) {
      if (callback) callback({ success: false, error: 'Room not found' });
      return;
    }

    if (room.players.length >= room.maxPlayers) {
      if (callback) callback({ success: false, error: 'Room is full' });
      return;
    }

    // Check if already in room (rejoin case — skip deduction)
    if (room.players.some(p => p.uid === auth.uid)) {
      socket.join(data.roomId);
      roomManager.setPlayerRoom(auth.uid, data.roomId);
      socket.emit('game:state', getClientState(room));
      socket.emit('game:your_cards', getPlayerCards(room, auth.uid));
      if (callback) callback({ success: true, roomId: data.roomId });
      return;
    }

    // Use room's default chips as the buy-in (ignore client's startingChips — security fix)
    const buyInAmount = room.defaultChips;

    // Validate and deduct buy-in
    const buyInResult = await deductBuyIn(auth.uid, buyInAmount);
    if (!buyInResult.success) {
      if (callback) callback({ success: false, error: buyInResult.error || 'Insufficient chips' });
      return;
    }

    const isJoiningMidGame = room.status === RoomStatus.Playing;

    const newPlayer: GamePlayer = {
      uid: auth.uid,
      displayName: auth.displayName,
      chips: buyInAmount,
      cards: [],
      hasFolded: isJoiningMidGame,
      currentBet: 0,
      totalContributed: 0,
      isReady: true,
      hasActed: false,
      lastAction: null,
      avatarIndex: data.avatarIndex ?? 0,
    };

    // Leave old room first
    const currentRoomId = roomManager.getPlayerRoom(auth.uid);
    if (currentRoomId && currentRoomId !== data.roomId) {
      socket.leave(currentRoomId);
      roomManager.removePlayerRoom(auth.uid);
    }

    const updated = {
      ...room,
      players: [...room.players, newPlayer],
      buyIns: { ...room.buyIns, [auth.uid]: buyInAmount },
    };
    roomManager.setRoom(updated);
    roomManager.setPlayerRoom(auth.uid, data.roomId);
    socket.join(data.roomId);

    broadcastRoomFn(data.roomId);

    // Send updated balance to client
    if (buyInResult.newBalance !== undefined) {
      socket.emit('balance:update', { balance: buyInResult.newBalance });
    }

    if (callback) callback({ success: true, roomId: data.roomId, newBalance: buyInResult.newBalance });
  });

  // Join private room by PIN
  socket.on('room:join_private', (data: {
    pin: string;
    startingChips?: number;
    avatarIndex?: number;
  }, callback?: (res: any) => void) => {
    const roomId = `PRIV_${data.pin}`;
    // Reuse the join handler
    socket.emit('room:join', { roomId, startingChips: data.startingChips, avatarIndex: data.avatarIndex }, callback);
  });

  // Leave a room
  socket.on('room:leave', async (data: { roomId: string }, callback?: (res: any) => void) => {
    const { handlePlayerLeave } = require('../engine/GameEngine');
    const room = roomManager.getRoom(data.roomId);
    if (!room) {
      if (callback) callback({ success: true });
      return;
    }

    // Capture player's current chip count BEFORE leave (which may zero them)
    const leavingPlayer = room.players.find(p => p.uid === auth.uid);
    const isSitAndGo = room.gameType === 'sitandgo';
    const finalChips = isSitAndGo ? 0 : (leavingPlayer?.chips ?? 0);
    const buyIn = room.buyIns?.[auth.uid] ?? 0;

    const updated = handlePlayerLeave(room, auth.uid);
    roomManager.removePlayerRoom(auth.uid);
    socket.leave(data.roomId);

    if (updated.players.length === 0) {
      roomManager.deleteRoom(data.roomId);
    } else {
      roomManager.setRoom(updated);
      broadcastRoomFn(data.roomId);
    }

    // Credit chips back to Firestore
    await creditChips(auth.uid, finalChips);

    // Send updated balance to client
    if (finalChips > 0) {
      const newBalance = await getBalance(auth.uid);
      if (newBalance >= 0) {
        socket.emit('balance:update', { balance: newBalance });
      }
    }

    // Record game result
    if (buyIn > 0 || finalChips > 0) {
      recordGameResult({
        roomId: data.roomId,
        gameType: room.gameType,
        players: [{
          uid: auth.uid,
          buyIn,
          cashOut: finalChips,
          netResult: finalChips - buyIn,
        }],
        winnerIds: room.winnerIds,
        winningHand: room.winningHandName,
      });
    }

    if (callback) callback({ success: true });
  });

  // Toggle ready
  socket.on('room:ready', (data: { roomId: string }) => {
    const room = roomManager.getRoom(data.roomId);
    if (!room) return;

    const playerIdx = room.players.findIndex(p => p.uid === auth.uid);
    if (playerIdx === -1) return;

    const updatedPlayers = room.players.map((p, i) => {
      if (i === playerIdx) return { ...p, isReady: !p.isReady };
      return p;
    });

    roomManager.setRoom({ ...room, players: updatedPlayers });
    broadcastRoomFn(data.roomId);
  });

  // Start game
  socket.on('room:start', (data: { roomId: string }, callback?: (res: any) => void) => {
    const room = roomManager.getRoom(data.roomId);
    if (!room) {
      if (callback) callback({ success: false, error: 'Room not found' });
      return;
    }

    if (room.hostId !== auth.uid) {
      if (callback) callback({ success: false, error: 'Only host can start' });
      return;
    }

    if (room.players.length < 2) {
      if (callback) callback({ success: false, error: 'Need at least 2 players' });
      return;
    }

    const updated = startGame(room);
    roomManager.setRoom(updated);

    // Send each player their private cards
    broadcastRoomFn(data.roomId);
    sendPrivateCards(socket, data.roomId, updated, roomManager);

    // Start turn timer
    if (updated.currentTurnPlayerId) {
      startTimerFn(data.roomId, updated.turnTimeLimit);

      // If first turn is a bot, trigger bot action
      if (isBot(updated.currentTurnPlayerId)) {
        socket.emit('_bot_turn', { roomId: data.roomId, botUid: updated.currentTurnPlayerId });
      }
    }

    if (callback) callback({ success: true });
  });

  // Request current room state (client missed the broadcast)
  socket.on('room:request_state', (data: { roomId: string }) => {
    const room = roomManager.getRoom(data.roomId);
    if (!room) return;

    const clientState = getClientState(room);
    socket.emit('game:state', clientState);
    socket.emit('game:your_cards', getPlayerCards(room, auth.uid));
  });

  // Add bots to room
  socket.on('room:add_bots', (data: { roomId: string; count?: number }, callback?: (res: any) => void) => {
    const room = roomManager.getRoom(data.roomId);
    if (!room) {
      if (callback) callback({ success: false, error: 'Room not found' });
      return;
    }

    if (room.hostId !== auth.uid) {
      if (callback) callback({ success: false, error: 'Only host can add bots' });
      return;
    }

    const spotsAvailable = room.maxPlayers - room.players.length;
    const count = Math.min(data.count ?? spotsAvailable, spotsAvailable);
    if (count <= 0) {
      if (callback) callback({ success: true });
      return;
    }

    const startingChips = room.players.length > 0 ? room.players[0].chips : room.defaultChips;
    const existingNames = new Set(room.players.map(p => p.displayName));
    const bots = generateBots(count, startingChips, existingNames);

    const updated = { ...room, players: [...room.players, ...bots] };
    roomManager.setRoom(updated);
    broadcastRoomFn(data.roomId);

    if (callback) callback({ success: true });
  });

  // Rebuy (buy back in after busting)
  socket.on('room:rebuy', async (data: { roomId: string; amount: number; avatarIndex?: number }, callback?: (res: any) => void) => {
    const room = roomManager.getRoom(data.roomId);
    if (!room) {
      if (callback) callback({ success: false, error: 'Room not found' });
      return;
    }

    let player = room.players.find(p => p.uid === auth.uid);

    // Player may have been removed from the players array after busting (newHand filters out 0-chip players).
    // For cash/quickplay games, allow them to rebuy back in.
    const isSitAndGo = room.gameType === 'sitandgo' || room.gameType === 'sitandgo_8max';
    if (!player && isSitAndGo) {
      if (callback) callback({ success: false, error: 'Eliminated from tournament' });
      return;
    }

    if (player && player.chips > 0) {
      if (callback) callback({ success: false, error: 'You still have chips' });
      return;
    }

    const amount = data.amount;
    if (amount <= 0) {
      if (callback) callback({ success: false, error: 'Invalid amount' });
      return;
    }

    // Validate and deduct buy-in
    const buyInResult = await deductBuyIn(auth.uid, amount);
    if (!buyInResult.success) {
      if (callback) callback({ success: false, error: buyInResult.error || 'Insufficient chips' });
      return;
    }

    let updatedPlayers;
    if (player) {
      // Player still in the array (chips === 0) — update their chips
      updatedPlayers = room.players.map(p => {
        if (p.uid === auth.uid) return { ...p, chips: amount };
        return p;
      });
    } else {
      // Player was removed after busting — re-add them to the room
      const newPlayer: GamePlayer = {
        uid: auth.uid,
        displayName: auth.displayName,
        chips: amount,
        cards: [],
        hasFolded: true,
        currentBet: 0,
        totalContributed: 0,
        isReady: true,
        hasActed: false,
        lastAction: null,
        avatarIndex: data.avatarIndex ?? 0,
      };
      updatedPlayers = [...room.players, newPlayer];
    }
    const updatedBuyIns = { ...room.buyIns, [auth.uid]: (room.buyIns[auth.uid] ?? 0) + amount };
    roomManager.setRoom({ ...room, players: updatedPlayers, buyIns: updatedBuyIns });

    broadcastRoomFn(data.roomId);

    // Send updated balance to client
    if (buyInResult.newBalance !== undefined) {
      socket.emit('balance:update', { balance: buyInResult.newBalance });
    }

    if (callback) callback({ success: true, newBalance: buyInResult.newBalance });
  });
}

/** Send private cards to all players in a room via their individual sockets */
function sendPrivateCards(
  triggerSocket: Socket,
  roomId: string,
  room: import('../types').RoomState,
  roomManager: RoomManager,
): void {
  const io = triggerSocket.nsp;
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
