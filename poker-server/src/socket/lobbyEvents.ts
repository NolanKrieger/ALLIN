import { Socket } from "socket.io";
import { getSocketAuth } from "../auth/tokenVerifier";
import { RoomManager } from "../rooms/RoomManager";
import { Matchmaker } from "../rooms/Matchmaker";
import { getClientState, getPlayerCards } from "../rooms/Room";
import { RoomStatus, GamePlayer } from "../types";
import { deductBuyIn } from "../services/ChipService";
import { generateBots } from "../engine/BotAI";

/**
 * Register lobby / matchmaking event handlers.
 */
export function registerLobbyEvents(
  socket: Socket,
  roomManager: RoomManager,
  matchmaker: Matchmaker,
  broadcastRoomFn: (roomId: string) => Promise<void>,
): void {
  const auth = getSocketAuth(socket);

  // List available rooms
  socket.on(
    "lobby:list",
    async (data: { gameType?: string }, callback?: (res: any) => void) => {
      const gameType = data.gameType ?? "cash";
      const rooms = await roomManager.getJoinableRooms(gameType, auth.uid);
      const clientRooms = rooms.map((r) => ({
        id: r.id,
        hostId: r.hostId,
        playerCount: r.players.length,
        maxPlayers: r.maxPlayers,
        bigBlind: r.bigBlind,
        status: r.status,
        gameType: r.gameType,
      }));

      if (callback) callback({ success: true, rooms: clientRooms });
    },
  );

  // Quick play matchmaking
  socket.on(
    "lobby:quickplay",
    async (
      data: {
        bigBlind: number;
        startingChips: number;
        avatarIndex?: number;
        fillBots?: boolean;
      },
      callback?: (res: any) => void,
    ) => {
      // Leave current room first
      const currentRoomId = await roomManager.getPlayerRoom(auth.uid);
      if (currentRoomId) {
        socket.leave(currentRoomId);
        await roomManager.removePlayerRoom(auth.uid);
      }

      const buyInResult = await deductBuyIn(auth.uid, data.startingChips);
      if (!buyInResult.success) {
        if (callback)
          callback({
            success: false,
            error: buyInResult.error || "Insufficient chips",
          });
        return;
      }

      console.log(
        `[QuickPlay] ${auth.displayName} looking for ${data.bigBlind} blind game`,
      );

      const room = await matchmaker.findOrCreateQuickPlay({
        uid: auth.uid,
        displayName: auth.displayName,
        bigBlind: data.bigBlind,
        startingChips: data.startingChips,
        avatarIndex: data.avatarIndex,
      });

      console.log(
        `[QuickPlay] ${auth.displayName} → room ${room.id} (${room.players.length} players)`,
      );

      const isCreator = room.players.some((p) => p.uid === auth.uid);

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
          buyIns: { ...room.buyIns, [auth.uid]: data.startingChips },
        };
        await roomManager.setRoom(updated);
      } else {
        const updated = {
          ...room,
          buyIns: { ...room.buyIns, [auth.uid]: data.startingChips },
        };
        await roomManager.setRoom(updated);
      }

      await roomManager.setPlayerRoom(auth.uid, room.id);
      socket.join(room.id);

      // Fill with bots if requested
      if (data.fillBots) {
        const latestRoom = await roomManager.getRoom(room.id);
        if (latestRoom) {
          const spots = latestRoom.maxPlayers - latestRoom.players.length;
          if (spots > 0) {
            const existingNames = new Set(
              latestRoom.players.map((p) => p.displayName),
            );
            const bots = generateBots(spots, data.startingChips, existingNames);
            await roomManager.setRoom({
              ...latestRoom,
              players: [...latestRoom.players, ...bots],
            });
          }
        }
      }

      await broadcastRoomFn(room.id);

      if (buyInResult.newBalance !== undefined) {
        socket.emit("balance:update", { balance: buyInResult.newBalance });
      }

      if (callback)
        callback({
          success: true,
          roomId: room.id,
          newBalance: buyInResult.newBalance,
        });
    },
  );

  // Sit & Go matchmaking
  socket.on(
    "lobby:sitandgo",
    async (
      data: {
        buyIn: number;
        startingChips: number;
        maxPlayers?: number;
        avatarIndex?: number;
        fillBots?: boolean;
      },
      callback?: (res: any) => void,
    ) => {
      const currentRoomId = await roomManager.getPlayerRoom(auth.uid);
      if (currentRoomId) {
        socket.leave(currentRoomId);
        await roomManager.removePlayerRoom(auth.uid);
      }

      const buyInResult = await deductBuyIn(auth.uid, data.buyIn);
      if (!buyInResult.success) {
        if (callback)
          callback({
            success: false,
            error: buyInResult.error || "Insufficient chips",
          });
        return;
      }

      const room = await matchmaker.findOrCreateSitAndGo({
        uid: auth.uid,
        displayName: auth.displayName,
        buyIn: data.buyIn,
        startingChips: data.startingChips,
        maxPlayers: data.maxPlayers,
        avatarIndex: data.avatarIndex,
      });

      const isCreator = room.players.some((p) => p.uid === auth.uid);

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
        await roomManager.setRoom(updated);
      } else {
        const updated = {
          ...room,
          buyIns: { ...room.buyIns, [auth.uid]: data.buyIn },
        };
        await roomManager.setRoom(updated);
      }

      await roomManager.setPlayerRoom(auth.uid, room.id);
      socket.join(room.id);

      // Fill with bots if requested
      if (data.fillBots) {
        const latestRoom = await roomManager.getRoom(room.id);
        if (latestRoom) {
          const spots = latestRoom.maxPlayers - latestRoom.players.length;
          if (spots > 0) {
            const existingNames = new Set(
              latestRoom.players.map((p) => p.displayName),
            );
            const bots = generateBots(spots, data.startingChips, existingNames);
            await roomManager.setRoom({
              ...latestRoom,
              players: [...latestRoom.players, ...bots],
            });
          }
        }
      }

      await broadcastRoomFn(room.id);

      if (buyInResult.newBalance !== undefined) {
        socket.emit("balance:update", { balance: buyInResult.newBalance });
      }

      if (callback)
        callback({
          success: true,
          roomId: room.id,
          newBalance: buyInResult.newBalance,
        });
    },
  );
}
