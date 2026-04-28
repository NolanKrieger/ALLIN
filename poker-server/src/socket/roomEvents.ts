import { Socket } from "socket.io";
import { getSocketAuth } from "../auth/tokenVerifier";
import { RoomManager } from "../rooms/RoomManager";
import {
  createRoom as createRoomState,
  getClientState,
  getPlayerCards,
} from "../rooms/Room";
import { startGame, handlePlayerLeave } from "../engine/GameEngine";
import { generateBots, isBot } from "../engine/BotAI";
import { RoomStatus, GamePlayer } from "../types";
import {
  deductBuyIn,
  creditChips,
  getBalance,
  recordGameResult,
} from "../services/ChipService";
import { handleCashGameEloSettlement } from "../services/EloService";
import { checkRateLimit } from "../middleware/RateLimiter";
import { validateRoomCreation, isValidRoomId } from "../middleware/Validator";

/**
 * Register room-related socket event handlers.
 */
export function registerRoomEvents(
  socket: Socket,
  roomManager: RoomManager,
  broadcastRoomFn: (roomId: string) => Promise<void>,
  startTimerFn: (roomId: string, seconds: number) => void,
): void {
  const auth = getSocketAuth(socket);

  // Create a room
  socket.on(
    "room:create",
    async (
      data: {
        bigBlind?: number;
        startingChips?: number;
        maxPlayers?: number;
        gameType?: string;
        isPrivate?: boolean;
        avatarIndex?: number;
      },
      callback?: (res: any) => void,
    ) => {
      if (!checkRateLimit(socket.id, "room:create")) {
        if (callback)
          callback({ success: false, error: "Rate limited - slow down" });
        return;
      }

      const validation = validateRoomCreation(data);
      if (!validation.valid) {
        if (callback) callback({ success: false, error: validation.error });
        return;
      }

      // Leave current room first
      const currentRoomId = await roomManager.getPlayerRoom(auth.uid);
      if (currentRoomId) {
        socket.leave(currentRoomId);
        await roomManager.removePlayerRoom(auth.uid);
      }

      const startingChips = data.startingChips ?? 1000;

      const buyInResult = await deductBuyIn(auth.uid, startingChips);
      if (!buyInResult.success) {
        if (callback)
          callback({
            success: false,
            error: buyInResult.error || "Insufficient chips",
          });
        return;
      }

      const roomId = data.isPrivate
        ? `PRIV_${roomManager.generateRoomPin()}`
        : await roomManager.generateRoomId();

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

      await roomManager.setRoom(room);
      await roomManager.setPlayerRoom(auth.uid, roomId);
      socket.join(roomId);

      const clientState = getClientState(room);
      socket.emit("game:state", clientState);

      if (buyInResult.newBalance !== undefined) {
        socket.emit("balance:update", { balance: buyInResult.newBalance });
      }

      if (callback)
        callback({
          success: true,
          roomId,
          pin: data.isPrivate ? roomId.replace("PRIV_", "") : undefined,
          newBalance: buyInResult.newBalance,
        });
    },
  );

  // Join a room
  socket.on(
    "room:join",
    async (
      data: {
        roomId: string;
        startingChips?: number;
        avatarIndex?: number;
      },
      callback?: (res: any) => void,
    ) => {
      if (!checkRateLimit(socket.id, "room:join")) {
        if (callback)
          callback({ success: false, error: "Rate limited - slow down" });
        return;
      }

      if (!isValidRoomId(data.roomId)) {
        if (callback) callback({ success: false, error: "Invalid room ID" });
        return;
      }

      const room = await roomManager.getRoom(data.roomId);
      if (!room) {
        if (callback) callback({ success: false, error: "Room not found" });
        return;
      }

      if (room.players.length >= room.maxPlayers) {
        if (callback) callback({ success: false, error: "Room is full" });
        return;
      }

      // Check if already in room (rejoin case — skip deduction)
      if (room.players.some((p) => p.uid === auth.uid)) {
        socket.join(data.roomId);
        await roomManager.setPlayerRoom(auth.uid, data.roomId);
        socket.emit("game:state", getClientState(room));
        socket.emit("game:your_cards", getPlayerCards(room, auth.uid));
        if (callback) callback({ success: true, roomId: data.roomId });
        return;
      }

      const buyInAmount = room.defaultChips;

      const buyInResult = await deductBuyIn(auth.uid, buyInAmount);
      if (!buyInResult.success) {
        if (callback)
          callback({
            success: false,
            error: buyInResult.error || "Insufficient chips",
          });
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
      const currentRoomId = await roomManager.getPlayerRoom(auth.uid);
      if (currentRoomId && currentRoomId !== data.roomId) {
        socket.leave(currentRoomId);
        await roomManager.removePlayerRoom(auth.uid);
      }

      const updated = {
        ...room,
        players: [...room.players, newPlayer],
        buyIns: { ...room.buyIns, [auth.uid]: buyInAmount },
      };
      await roomManager.setRoom(updated);
      await roomManager.setPlayerRoom(auth.uid, data.roomId);
      socket.join(data.roomId);

      await broadcastRoomFn(data.roomId);

      if (buyInResult.newBalance !== undefined) {
        socket.emit("balance:update", { balance: buyInResult.newBalance });
      }

      if (callback)
        callback({
          success: true,
          roomId: data.roomId,
          newBalance: buyInResult.newBalance,
        });
    },
  );

  // Join private room by PIN
  socket.on(
    "room:join_private",
    (
      data: {
        pin: string;
        startingChips?: number;
        avatarIndex?: number;
      },
      callback?: (res: any) => void,
    ) => {
      const roomId = `PRIV_${data.pin}`;
      socket.emit(
        "room:join",
        {
          roomId,
          startingChips: data.startingChips,
          avatarIndex: data.avatarIndex,
        },
        callback,
      );
    },
  );

  // Leave a room
  socket.on(
    "room:leave",
    async (data: { roomId: string }, callback?: (res: any) => void) => {
      const room = await roomManager.getRoom(data.roomId);
      if (!room) {
        if (callback) callback({ success: true });
        return;
      }

      // Tournament tables: forfeit chips and let TournamentService handle bust
      if (room.tournamentId) {
        const updatedPlayers = room.players.map((p) =>
          p.uid === auth.uid ? { ...p, chips: 0, hasFolded: true } : p,
        );
        await roomManager.setRoom({ ...room, players: updatedPlayers });
        await roomManager.removePlayerRoom(auth.uid);
        socket.leave(data.roomId);
        await broadcastRoomFn(data.roomId);
        if (callback) callback({ success: true });
        return;
      }

      const leavingPlayer = room.players.find((p) => p.uid === auth.uid);
      const isSitAndGo = room.gameType === "sitandgo";
      const finalChips = isSitAndGo ? 0 : (leavingPlayer?.chips ?? 0);
      const buyIn = room.buyIns?.[auth.uid] ?? 0;

      const updated = handlePlayerLeave(room, auth.uid);
      await roomManager.removePlayerRoom(auth.uid);
      socket.leave(data.roomId);

      if (updated.players.length === 0) {
        await roomManager.deleteRoom(data.roomId);
      } else {
        await roomManager.setRoom(updated);
        await broadcastRoomFn(data.roomId);
      }

      await creditChips(auth.uid, finalChips);

      if (finalChips > 0) {
        const newBalance = await getBalance(auth.uid);
        if (newBalance >= 0) {
          socket.emit("balance:update", { balance: newBalance });
        }
      }

      if (buyIn > 0 || finalChips > 0) {
        recordGameResult({
          roomId: data.roomId,
          gameType: room.gameType,
          players: [
            {
              uid: auth.uid,
              buyIn,
              cashOut: finalChips,
              netResult: finalChips - buyIn,
            },
          ],
          winnerIds: room.winnerIds,
          winningHand: room.winningHandName,
        });
      }

      // Cash game ELO settlement
      if (
        room.gameType === "cash" &&
        leavingPlayer &&
        updated.players.length > 0
      ) {
        const humanOpponents = updated.players.filter((p) => !isBot(p.uid));
        if (humanOpponents.length > 0) {
          handleCashGameEloSettlement(
            {
              uid: auth.uid,
              displayName: leavingPlayer.displayName,
              chips: finalChips,
              buyIn,
            },
            humanOpponents.map((p) => ({
              uid: p.uid,
              displayName: p.displayName,
              chips: p.chips,
              buyIn: room.buyIns?.[p.uid] ?? 0,
            })),
            data.roomId,
          )
            .then((results) => {
              if (!results) return;
              const leaverResult = results.find((r) => r.uid === auth.uid);
              if (leaverResult) {
                socket.emit("cash:elo_update", {
                  eloDelta: leaverResult.eloDelta,
                  newElo: leaverResult.newElo,
                });
              }
              const io = socket.nsp;
              for (const r of results) {
                if (r.uid === auth.uid || r.eloDelta === 0) continue;
                for (const [, s] of io.sockets) {
                  if ((s.data as any)?.auth?.uid === r.uid) {
                    s.emit("cash:elo_update", {
                      eloDelta: r.eloDelta,
                      newElo: r.newElo,
                    });
                    break;
                  }
                }
              }
            })
            .catch((e) => console.error("[CashELO] Settlement error:", e));
        }
      }

      if (callback) callback({ success: true });
    },
  );

  // Toggle ready
  socket.on("room:ready", async (data: { roomId: string }) => {
    const room = await roomManager.getRoom(data.roomId);
    if (!room) return;

    const playerIdx = room.players.findIndex((p) => p.uid === auth.uid);
    if (playerIdx === -1) return;

    const updatedPlayers = room.players.map((p, i) => {
      if (i === playerIdx) return { ...p, isReady: !p.isReady };
      return p;
    });

    await roomManager.setRoom({ ...room, players: updatedPlayers });
    await broadcastRoomFn(data.roomId);
  });

  // Start game
  socket.on(
    "room:start",
    async (data: { roomId: string }, callback?: (res: any) => void) => {
      const room = await roomManager.getRoom(data.roomId);
      if (!room) {
        if (callback) callback({ success: false, error: "Room not found" });
        return;
      }

      if (room.hostId !== auth.uid) {
        if (callback)
          callback({ success: false, error: "Only host can start" });
        return;
      }

      if (room.players.length < 2) {
        if (callback)
          callback({ success: false, error: "Need at least 2 players" });
        return;
      }

      const updated = startGame(room);
      await roomManager.setRoom(updated);

      await broadcastRoomFn(data.roomId);
      sendPrivateCards(socket, data.roomId, updated);

      if (updated.currentTurnPlayerId) {
        startTimerFn(data.roomId, updated.turnTimeLimit);

        if (isBot(updated.currentTurnPlayerId)) {
          socket.emit("_bot_turn", {
            roomId: data.roomId,
            botUid: updated.currentTurnPlayerId,
          });
        }
      }

      if (callback) callback({ success: true });
    },
  );

  // Request current room state
  socket.on("room:request_state", async (data: { roomId: string }) => {
    const room = await roomManager.getRoom(data.roomId);
    if (!room) return;

    const clientState = getClientState(room);
    socket.emit("game:state", clientState);
    socket.emit("game:your_cards", getPlayerCards(room, auth.uid));
  });

  // Add bots to room
  socket.on(
    "room:add_bots",
    async (
      data: { roomId: string; count?: number },
      callback?: (res: any) => void,
    ) => {
      const room = await roomManager.getRoom(data.roomId);
      if (!room) {
        if (callback) callback({ success: false, error: "Room not found" });
        return;
      }

      if (room.hostId !== auth.uid) {
        if (callback)
          callback({ success: false, error: "Only host can add bots" });
        return;
      }

      const spotsAvailable = room.maxPlayers - room.players.length;
      const count = Math.min(data.count ?? spotsAvailable, spotsAvailable);
      if (count <= 0) {
        if (callback) callback({ success: true });
        return;
      }

      const startingChips =
        room.players.length > 0 ? room.players[0].chips : room.defaultChips;
      const existingNames = new Set(room.players.map((p) => p.displayName));
      const bots = generateBots(count, startingChips, existingNames);

      const updated = { ...room, players: [...room.players, ...bots] };
      await roomManager.setRoom(updated);
      await broadcastRoomFn(data.roomId);

      if (callback) callback({ success: true });
    },
  );

  // Rebuy (buy back in after busting)
  socket.on(
    "room:rebuy",
    async (
      data: { roomId: string; amount: number; avatarIndex?: number },
      callback?: (res: any) => void,
    ) => {
      const room = await roomManager.getRoom(data.roomId);
      if (!room) {
        if (callback) callback({ success: false, error: "Room not found" });
        return;
      }

      if (room.tournamentId) {
        if (callback)
          callback({ success: false, error: "No rebuys in tournaments" });
        return;
      }

      let player = room.players.find((p) => p.uid === auth.uid);

      const isSitAndGo =
        room.gameType === "sitandgo" || room.gameType === "sitandgo_8max";
      if (!player && isSitAndGo) {
        if (callback)
          callback({ success: false, error: "Eliminated from tournament" });
        return;
      }

      if (player && player.chips > 0) {
        if (callback)
          callback({ success: false, error: "You still have chips" });
        return;
      }

      const amount = data.amount;
      if (amount <= 0) {
        if (callback) callback({ success: false, error: "Invalid amount" });
        return;
      }

      const buyInResult = await deductBuyIn(auth.uid, amount);
      if (!buyInResult.success) {
        if (callback)
          callback({
            success: false,
            error: buyInResult.error || "Insufficient chips",
          });
        return;
      }

      let updatedPlayers;
      if (player) {
        updatedPlayers = room.players.map((p) => {
          if (p.uid === auth.uid) return { ...p, chips: amount };
          return p;
        });
      } else {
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
      const updatedBuyIns = {
        ...room.buyIns,
        [auth.uid]: (room.buyIns[auth.uid] ?? 0) + amount,
      };
      await roomManager.setRoom({
        ...room,
        players: updatedPlayers,
        buyIns: updatedBuyIns,
      });

      await broadcastRoomFn(data.roomId);

      if (buyInResult.newBalance !== undefined) {
        socket.emit("balance:update", { balance: buyInResult.newBalance });
      }

      if (callback)
        callback({ success: true, newBalance: buyInResult.newBalance });
    },
  );
}

/** Send private cards to all players in a room via their individual sockets */
function sendPrivateCards(
  triggerSocket: Socket,
  roomId: string,
  room: import("../types").RoomState,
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
      s.emit("game:your_cards", cards);
    }
  }
}
