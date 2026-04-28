import { Socket } from "socket.io";
import { getSocketAuth } from "../auth/tokenVerifier";
import { RoomManager } from "../rooms/RoomManager";
import {
  getClientState,
  getPlayerCards,
  getShowdownCards,
} from "../rooms/Room";
import { processAction, newHand, startGame } from "../engine/GameEngine";
import { isBot, decideBotAction } from "../engine/BotAI";
import { RoomStatus, GamePhase, RoomState } from "../types";
import { checkRateLimit } from "../middleware/RateLimiter";
import {
  isValidAction,
  isValidRaiseAmount,
  isValidRoomId,
} from "../middleware/Validator";
import { handleSngCompletion } from "../services/EloService";
import { creditChips } from "../services/ChipService";

/**
 * Register game action event handlers.
 */
export function registerGameEvents(
  socket: Socket,
  roomManager: RoomManager,
  broadcastRoomFn: (roomId: string) => Promise<void>,
  startTimerFn: (roomId: string, seconds: number) => void,
  clearTimerFn: (roomId: string) => void,
  handleTournamentPostHand: (roomId: string) => Promise<void>,
): void {
  const auth = getSocketAuth(socket);

  // Player action (fold, check, call, raise, allin)
  socket.on(
    "game:action",
    async (
      data: {
        roomId: string;
        action: string;
        raiseAmount?: number;
      },
      callback?: (res: any) => void,
    ) => {
      if (!checkRateLimit(socket.id, "game:action")) {
        if (callback)
          callback({ success: false, error: "Rate limited - slow down" });
        return;
      }

      if (!isValidRoomId(data.roomId)) {
        if (callback) callback({ success: false, error: "Invalid room ID" });
        return;
      }

      if (!isValidAction(data.action)) {
        if (callback) callback({ success: false, error: "Invalid action" });
        return;
      }

      if (
        data.action === "raise" &&
        data.raiseAmount !== undefined &&
        !isValidRaiseAmount(data.raiseAmount)
      ) {
        if (callback)
          callback({ success: false, error: "Invalid raise amount" });
        return;
      }

      const room = await roomManager.getRoom(data.roomId);
      if (!room) {
        if (callback) callback({ success: false, error: "Room not found" });
        return;
      }

      if (!room.players.some((p) => p.uid === auth.uid)) {
        if (callback) callback({ success: false, error: "Not in this room" });
        return;
      }

      if (room.currentTurnPlayerId !== auth.uid) {
        if (callback) callback({ success: false, error: "Not your turn" });
        return;
      }

      const updated = processAction(
        room,
        auth.uid,
        data.action,
        data.raiseAmount,
      );
      await roomManager.setRoom(updated);

      await broadcastRoomFn(data.roomId);

      if (
        updated.phase === GamePhase.Showdown ||
        updated.status === RoomStatus.Finished
      ) {
        clearTimerFn(data.roomId);
        sendShowdownCards(socket, data.roomId, updated);
        checkAndHandleSngCompletion(socket, data.roomId, updated);
        if (updated.tournamentId) {
          handleTournamentPostHand(data.roomId).catch((e) =>
            console.error(`[Tournament] post-hand error:`, e),
          );
        }
      } else if (updated.currentTurnPlayerId) {
        startTimerFn(data.roomId, updated.turnTimeLimit);

        if (isBot(updated.currentTurnPlayerId)) {
          scheduleBotAction(
            socket,
            data.roomId,
            updated.currentTurnPlayerId,
            roomManager,
            broadcastRoomFn,
            startTimerFn,
            clearTimerFn,
            handleTournamentPostHand,
          );
        }
      }

      if (callback) callback({ success: true });
    },
  );

  // New hand
  socket.on(
    "game:new_hand",
    async (data: { roomId: string }, callback?: (res: any) => void) => {
      if (!isValidRoomId(data.roomId)) {
        if (callback) callback({ success: false, error: "Invalid room ID" });
        return;
      }

      const room = await roomManager.getRoom(data.roomId);
      if (!room) {
        if (callback) callback({ success: false, error: "Room not found" });
        return;
      }

      if (room.hostId !== auth.uid) {
        if (callback)
          callback({
            success: false,
            error: "Only the host can start a new hand",
          });
        return;
      }

      const updated = newHand(room);
      await roomManager.setRoom(updated);

      await broadcastRoomFn(data.roomId);
      sendPrivateCardsToAll(socket, data.roomId, updated);

      if (
        updated.currentTurnPlayerId &&
        updated.status === RoomStatus.Playing
      ) {
        startTimerFn(data.roomId, updated.turnTimeLimit);

        if (isBot(updated.currentTurnPlayerId)) {
          scheduleBotAction(
            socket,
            data.roomId,
            updated.currentTurnPlayerId,
            roomManager,
            broadcastRoomFn,
            startTimerFn,
            clearTimerFn,
            handleTournamentPostHand,
          );
        }
      }

      if (callback) callback({ success: true });
    },
  );
}

/** Schedule a bot action with random delay */
function scheduleBotAction(
  socket: Socket,
  roomId: string,
  botUid: string,
  roomManager: RoomManager,
  broadcastRoomFn: (roomId: string) => Promise<void>,
  startTimerFn: (roomId: string, seconds: number) => void,
  clearTimerFn: (roomId: string) => void,
  handleTournamentPostHand: (roomId: string) => Promise<void>,
): void {
  const delay = Math.floor(Math.random() * 3000) + 1000;

  setTimeout(async () => {
    const room = await roomManager.getRoom(roomId);
    if (!room) return;
    if (room.currentTurnPlayerId !== botUid) return;

    const decision = decideBotAction(room, botUid);
    const updated = processAction(
      room,
      botUid,
      decision.action,
      decision.raiseAmount,
    );
    await roomManager.setRoom(updated);
    await broadcastRoomFn(roomId);

    if (
      updated.phase === GamePhase.Showdown ||
      updated.status === RoomStatus.Finished
    ) {
      clearTimerFn(roomId);
      sendShowdownCards(socket, roomId, updated);
      checkAndHandleSngCompletion(socket, roomId, updated);
      if (updated.tournamentId) {
        handleTournamentPostHand(roomId).catch((e) =>
          console.error(`[Tournament] bot post-hand error:`, e),
        );
      }
    } else if (updated.currentTurnPlayerId) {
      startTimerFn(roomId, updated.turnTimeLimit);

      if (isBot(updated.currentTurnPlayerId)) {
        scheduleBotAction(
          socket,
          roomId,
          updated.currentTurnPlayerId,
          roomManager,
          broadcastRoomFn,
          startTimerFn,
          clearTimerFn,
          handleTournamentPostHand,
        );
      }
    }
  }, delay);
}

/** Send showdown cards to all players in a room */
function sendShowdownCards(
  socket: Socket,
  roomId: string,
  room: RoomState,
): void {
  const showdownCards = getShowdownCards(room);
  const io = socket.nsp;
  io.to(roomId).emit("game:showdown", showdownCards);
}

/** Check if a sit-and-go game just ended and handle ELO + results */
function checkAndHandleSngCompletion(
  socket: Socket,
  roomId: string,
  room: RoomState,
): void {
  if (room.tournamentId) return;
  if (room.gameType !== "sitandgo") return;
  if (room.status !== RoomStatus.Finished) return;

  const playersWithChips = room.players.filter((p) => p.chips > 0);
  if (playersWithChips.length > 1) return;

  handleSngCompletion(room)
    .then((result) => {
      if (!result) return;

      for (const p of result.placements) {
        if (p.chipBonus && p.chipBonus > 0 && !isBot(p.uid)) {
          creditChips(p.uid, p.chipBonus).catch((e) => {
            console.error(`[SNG] Failed to credit chip bonus for ${p.uid}:`, e);
          });
        }
      }

      if (room.gameType === "sitandgo") {
        const winner = playersWithChips[0];
        if (winner && !isBot(winner.uid)) {
          creditChips(winner.uid, winner.chips).catch((e) => {
            console.error(`[SNG] Failed to credit winner chips:`, e);
          });
        }
      }

      const resultsPayload = {
        roomId,
        gameType: room.gameType,
        placements: result.placements.map((p) => ({
          uid: p.uid,
          displayName: p.displayName,
          place: p.place,
          chips: p.chips,
          oldElo: p.oldElo,
          newElo: p.newElo,
          eloDelta: p.eloDelta,
          chipBonus: p.chipBonus ?? 0,
        })),
      };

      const io = socket.nsp;
      io.to(roomId).emit("sng:results", resultsPayload);

      const eliminatedUids = new Set(
        (room.eliminatedPlayers ?? []).map((ep) => ep.uid),
      );
      if (eliminatedUids.size > 0) {
        for (const [, s] of io.sockets) {
          const sAuth = (s.data as any)?.auth;
          if (sAuth?.uid && eliminatedUids.has(sAuth.uid)) {
            s.emit("sng:results", resultsPayload);
          }
        }
      }
    })
    .catch((e) => {
      console.error(`[SNG] handleSngCompletion error for room ${roomId}:`, e);
    });
}

/** Send private cards to all players */
function sendPrivateCardsToAll(
  socket: Socket,
  roomId: string,
  room: RoomState,
): void {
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
      s.emit("game:your_cards", cards);
    }
  }
}
