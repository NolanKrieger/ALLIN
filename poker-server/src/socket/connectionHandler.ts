import { Server, Socket } from "socket.io";
import { getSocketAuth } from "../auth/tokenVerifier";
import { RoomManager } from "../rooms/RoomManager";
import { handlePlayerLeave } from "../engine/GameEngine";
import { getClientState, getPlayerCards } from "../rooms/Room";
import { creditChips, getBalance } from "../services/ChipService";
import { handleCashGameEloSettlement } from "../services/EloService";
import { isBot } from "../engine/BotAI";
import { checkRateLimit, clearRateLimitData } from "../middleware/RateLimiter";

/**
 * Handle socket connect/disconnect events.
 */
export function setupConnectionHandler(
  io: Server,
  roomManager: RoomManager,
  clearTimerFn: (roomId: string) => void,
  broadcastRoomFn: (roomId: string) => Promise<void>,
): void {
  io.on("connection", async (socket: Socket) => {
    const auth = getSocketAuth(socket);
    console.log(`[Connect] ${auth.displayName} (${auth.uid})`);

    // Check if player was in a room (reconnection)
    const existingRoomId = await roomManager.getPlayerRoom(auth.uid);
    if (existingRoomId) {
      const room = await roomManager.getRoom(existingRoomId);
      if (room && room.players.some((p) => p.uid === auth.uid)) {
        socket.join(existingRoomId);
        socket.emit("game:state", getClientState(room));
        socket.emit("game:your_cards", getPlayerCards(room, auth.uid));
        console.log(
          `[Reconnect] ${auth.displayName} rejoined room ${existingRoomId}`,
        );
      }
    }

    // Balance request handler
    socket.on("balance:get", async () => {
      if (!checkRateLimit(socket.id, "balance:get")) return;

      const balance = await getBalance(auth.uid);
      if (balance >= 0) {
        socket.emit("balance:update", { balance });
      }
    });

    // Handle disconnect
    socket.on("disconnect", (reason) => {
      console.log(`[Disconnect] ${auth.displayName} (${auth.uid}): ${reason}`);
      clearRateLimitData(socket.id);

      if (
        reason === "client namespace disconnect" ||
        reason === "server namespace disconnect"
      ) {
        handleDisconnectLeave(
          socket,
          auth.uid,
          roomManager,
          clearTimerFn,
          broadcastRoomFn,
          io,
        );
      } else {
        // For transport closes, give them 15 seconds to reconnect
        setTimeout(() => {
          let reconnected = false;
          for (const [, s] of io.sockets.sockets) {
            const sAuth = (s.data as any).auth;
            if (sAuth && sAuth.uid === auth.uid && s.id !== socket.id) {
              reconnected = true;
              break;
            }
          }

          if (!reconnected) {
            handleDisconnectLeave(
              socket,
              auth.uid,
              roomManager,
              clearTimerFn,
              broadcastRoomFn,
              io,
            );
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
  broadcastRoomFn: (roomId: string) => Promise<void>,
  io: Server,
): Promise<void> {
  const roomId = await roomManager.getPlayerRoom(uid);
  if (!roomId) return;

  const room = await roomManager.getRoom(roomId);
  if (!room) return;

  const leavingPlayer = room.players.find((p) => p.uid === uid);
  const isSitAndGo = room.gameType === "sitandgo";
  const isTournament = !!room.tournamentId;
  // Tournament chips never refund — payouts happen at tournament end
  const finalChips =
    isSitAndGo || isTournament ? 0 : (leavingPlayer?.chips ?? 0);

  const updated = handlePlayerLeave(room, uid);
  await roomManager.removePlayerRoom(uid);

  if (updated.players.length === 0) {
    clearTimerFn(roomId);
    await roomManager.deleteRoom(roomId);
  } else {
    await roomManager.setRoom(updated);
    await broadcastRoomFn(roomId);
  }

  await creditChips(uid, finalChips);

  // Cash game ELO settlement on disconnect
  if (room.gameType === "cash" && leavingPlayer && updated.players.length > 0) {
    const buyIn = room.buyIns?.[uid] ?? 0;
    const humanOpponents = updated.players.filter((p) => !isBot(p.uid));
    if (humanOpponents.length > 0) {
      handleCashGameEloSettlement(
        {
          uid,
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
        roomId,
      )
        .then((results) => {
          if (!results) return;
          for (const r of results) {
            if (r.uid === uid || r.eloDelta === 0) continue;
            for (const [, s] of io.sockets.sockets) {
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
        .catch((e) =>
          console.error("[CashELO] Disconnect settlement error:", e),
        );
    }
  }
}
