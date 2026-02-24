import { Socket } from 'socket.io';
import { getSocketAuth } from '../auth/tokenVerifier';
import { RoomManager } from '../rooms/RoomManager';
import { Matchmaker } from '../rooms/Matchmaker';
import { getClientState, getPlayerCards } from '../rooms/Room';
import { RoomStatus, GamePlayer } from '../types';
import { deductBuyIn } from '../services/ChipService';

/**
 * Register lobby / matchmaking event handlers.
 */
export function registerLobbyEvents(
  socket: Socket,
  roomManager: RoomManager,
  matchmaker: Matchmaker,
  broadcastRoomFn: (roomId: string) => void,
): void {
  const auth = getSocketAuth(socket);

  // List available rooms
  socket.on('lobby:list', (data: { gameType?: string }, callback?: (res: any) => void) => {
    const gameType = data.gameType ?? 'cash';
    const rooms = roomManager.getJoinableRooms(gameType, auth.uid);
    const clientRooms = rooms.map(r => ({
      id: r.id,
      hostId: r.hostId,
      playerCount: r.players.length,
      maxPlayers: r.maxPlayers,
      bigBlind: r.bigBlind,
      status: r.status,
      gameType: r.gameType,
    }));

    if (callback) callback({ success: true, rooms: clientRooms });
  });

  // Quick play matchmaking
  socket.on('lobby:quickplay', async (data: {
    bigBlind: number;
    startingChips: number;
    avatarIndex?: number;
  }, callback?: (res: any) => void) => {
    // Leave current room first
    const currentRoomId = roomManager.getPlayerRoom(auth.uid);
    if (currentRoomId) {
      socket.leave(currentRoomId);
      roomManager.removePlayerRoom(auth.uid);
    }

    // Validate and deduct buy-in BEFORE matchmaking
    const buyInResult = await deductBuyIn(auth.uid, data.startingChips);
    if (!buyInResult.success) {
      if (callback) callback({ success: false, error: buyInResult.error || 'Insufficient chips' });
      return;
    }

    console.log(`[QuickPlay] ${auth.displayName} looking for ${data.bigBlind} blind game`);

    const room = matchmaker.findOrCreateQuickPlay({
      uid: auth.uid,
      displayName: auth.displayName,
      bigBlind: data.bigBlind,
      startingChips: data.startingChips,
      avatarIndex: data.avatarIndex,
    });

    console.log(`[QuickPlay] ${auth.displayName} → room ${room.id} (${room.players.length} players)`);

    // Check if we're already the creator (host)
    const isCreator = room.players.some(p => p.uid === auth.uid);

    if (!isCreator) {
      // Add ourselves to the room
      const newPlayer: GamePlayer = {
        uid: auth.uid,
        displayName: auth.displayName,
        chips: data.startingChips,
        cards: [],
        hasFolded: false,
        currentBet: 0,
        totalContributed: 0,
        isReady: true,
        hasActed: false,
        lastAction: null,
        avatarIndex: data.avatarIndex ?? 0,
      };
      const updated = {
        ...room,
        players: [...room.players, newPlayer],
        buyIns: { ...room.buyIns, [auth.uid]: data.startingChips },
      };
      roomManager.setRoom(updated);
    } else {
      // Host was created by matchmaker — track buy-in
      const updated = {
        ...room,
        buyIns: { ...room.buyIns, [auth.uid]: data.startingChips },
      };
      roomManager.setRoom(updated);
    }

    roomManager.setPlayerRoom(auth.uid, room.id);
    socket.join(room.id);
    broadcastRoomFn(room.id);

    // Send updated balance to client
    if (buyInResult.newBalance !== undefined) {
      socket.emit('balance:update', { balance: buyInResult.newBalance });
    }

    if (callback) callback({ success: true, roomId: room.id, newBalance: buyInResult.newBalance });
  });

  // Sit & Go matchmaking
  socket.on('lobby:sitandgo', async (data: {
    buyIn: number;
    startingChips: number;
    maxPlayers?: number;
    avatarIndex?: number;
  }, callback?: (res: any) => void) => {
    // Leave current room first
    const currentRoomId = roomManager.getPlayerRoom(auth.uid);
    if (currentRoomId) {
      socket.leave(currentRoomId);
      roomManager.removePlayerRoom(auth.uid);
    }

    // Validate and deduct buy-in BEFORE matchmaking
    const buyInResult = await deductBuyIn(auth.uid, data.buyIn);
    if (!buyInResult.success) {
      if (callback) callback({ success: false, error: buyInResult.error || 'Insufficient chips' });
      return;
    }

    const room = matchmaker.findOrCreateSitAndGo({
      uid: auth.uid,
      displayName: auth.displayName,
      buyIn: data.buyIn,
      startingChips: data.startingChips,
      maxPlayers: data.maxPlayers,
      avatarIndex: data.avatarIndex,
    });

    const isCreator = room.players.some(p => p.uid === auth.uid);

    if (!isCreator) {
      const newPlayer: GamePlayer = {
        uid: auth.uid,
        displayName: auth.displayName,
        chips: data.startingChips,
        cards: [],
        hasFolded: false,
        currentBet: 0,
        totalContributed: 0,
        isReady: true,
        hasActed: false,
        lastAction: null,
        avatarIndex: data.avatarIndex ?? 0,
      };
      const updated = {
        ...room,
        players: [...room.players, newPlayer],
        buyIns: { ...room.buyIns, [auth.uid]: data.buyIn },
      };
      roomManager.setRoom(updated);
    } else {
      const updated = {
        ...room,
        buyIns: { ...room.buyIns, [auth.uid]: data.buyIn },
      };
      roomManager.setRoom(updated);
    }

    roomManager.setPlayerRoom(auth.uid, room.id);
    socket.join(room.id);
    broadcastRoomFn(room.id);

    // Send updated balance to client
    if (buyInResult.newBalance !== undefined) {
      socket.emit('balance:update', { balance: buyInResult.newBalance });
    }

    if (callback) callback({ success: true, roomId: room.id, newBalance: buyInResult.newBalance });
  });
}
