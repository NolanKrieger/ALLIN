import { Server, Socket } from 'socket.io';
import { getSocketAuth } from '../auth/tokenVerifier';
import { RoomManager } from '../rooms/RoomManager';
import { handlePlayerLeave } from '../engine/GameEngine';
import { getClientState, getPlayerCards } from '../rooms/Room';
import { toClientGameState } from '../types';
import { creditChips, getBalance } from '../services/ChipService';
import { checkRateLimit, clearRateLimitData } from '../middleware/RateLimiter';

/**
 * Handle socket connect/disconnect events.
 */
export function setupConnectionHandler(
  io: Server,
  roomManager: RoomManager,
  clearTimerFn: (roomId: string) => void,
  broadcastRoomFn: (roomId: string) => void,
): void {
  io.on('connection', (socket: Socket) => {
    const auth = getSocketAuth(socket);
    console.log(`[Connect] ${auth.displayName} (${auth.uid})`);

    // Check if player was in a room (reconnection)
    const existingRoomId = roomManager.getPlayerRoom(auth.uid);
    if (existingRoomId) {
      const room = roomManager.getRoom(existingRoomId);
      if (room && room.players.some(p => p.uid === auth.uid)) {
        // Rejoin the socket room
        socket.join(existingRoomId);
        // Send current state
        socket.emit('game:state', getClientState(room));
        socket.emit('game:your_cards', getPlayerCards(room, auth.uid));
        console.log(`[Reconnect] ${auth.displayName} rejoined room ${existingRoomId}`);
      }
    }

    // Balance request handler
    socket.on('balance:get', async () => {
      if (!checkRateLimit(socket.id, 'balance:get')) {
        return; // Silently drop rate-limited balance requests
      }

      const balance = await getBalance(auth.uid);
      // -1 means no real balance tracking (dev mode) — don't send to client
      if (balance >= 0) {
        socket.emit('balance:update', { balance });
      }
    });

    // Handle disconnect
    socket.on('disconnect', (reason) => {
      console.log(`[Disconnect] ${auth.displayName} (${auth.uid}): ${reason}`);
      clearRateLimitData(socket.id);

      // Don't auto-leave on transport close - they might reconnect
      // Only leave if they explicitly left or timed out
      if (reason === 'client namespace disconnect' || reason === 'server namespace disconnect') {
        handleDisconnectLeave(socket, auth.uid, roomManager, clearTimerFn, broadcastRoomFn, io);
      } else {
        // For transport closes, give them 15 seconds to reconnect
        setTimeout(() => {
          // Check if they reconnected (another socket with same uid)
          const sockets = io.sockets.sockets;
          let reconnected = false;
          for (const [, s] of sockets) {
            const sAuth = (s.data as any).auth;
            if (sAuth && sAuth.uid === auth.uid && s.id !== socket.id) {
              reconnected = true;
              break;
            }
          }

          if (!reconnected) {
            handleDisconnectLeave(socket, auth.uid, roomManager, clearTimerFn, broadcastRoomFn, io);
          }
        }, 15_000);
      }
    });
  });
}

async function handleDisconnectLeave(
  socket: Socket,
  uid: string,
  roomManager: RoomManager,
  clearTimerFn: (roomId: string) => void,
  broadcastRoomFn: (roomId: string) => void,
  io: Server,
): Promise<void> {
  const roomId = roomManager.getPlayerRoom(uid);
  if (!roomId) return;

  const room = roomManager.getRoom(roomId);
  if (!room) return;

  // Capture player's current chip count BEFORE leave (which may zero them)
  const leavingPlayer = room.players.find(p => p.uid === uid);
  const isSitAndGo = room.gameType === 'sitandgo';
  const finalChips = isSitAndGo ? 0 : (leavingPlayer?.chips ?? 0);

  const updated = handlePlayerLeave(room, uid);
  roomManager.removePlayerRoom(uid);

  if (updated.players.length === 0) {
    clearTimerFn(roomId);
    roomManager.deleteRoom(roomId);
  } else {
    roomManager.setRoom(updated);
    broadcastRoomFn(roomId);
  }

  // Credit chips back to Firestore
  await creditChips(uid, finalChips);
}
