import { Socket } from "socket.io";
import { getSocketAuth } from "../auth/tokenVerifier";
import { TournamentService } from "../services/TournamentService";

/**
 * Register tournament-related socket event handlers.
 */
export function registerTournamentEvents(
  socket: Socket,
  tournamentService: TournamentService,
): void {
  const auth = getSocketAuth(socket);

  socket.on("tournament:list", (_data, callback?: (res: any) => void) => {
    const tournaments = tournamentService.listSummaries();
    if (callback) callback({ success: true, tournaments });
  });

  socket.on(
    "tournament:get",
    (data: { tournamentId: string }, callback?: (res: any) => void) => {
      const t = tournamentService.get(data.tournamentId);
      if (!t) {
        if (callback)
          callback({ success: false, error: "Tournament not found" });
        return;
      }
      tournamentService.subscribe(auth.uid, data.tournamentId);
      if (callback) callback({ success: true, tournament: t });
    },
  );

  socket.on(
    "tournament:register",
    async (
      data: { tournamentId: string; avatarIndex?: number; fillBots?: boolean },
      callback?: (res: any) => void,
    ) => {
      const result = await tournamentService.register({
        tournamentId: data.tournamentId,
        uid: auth.uid,
        displayName: auth.displayName,
        avatarIndex: data.avatarIndex ?? 0,
      });
      if (result.success && data.fillBots) {
        const t = tournamentService.get(data.tournamentId);
        if (t) {
          const needed = Math.max(0, t.minPlayers - t.players.length);
          if (needed > 0) tournamentService.fillWithBots(t, needed);
        }
      }
      if (result.success && result.newBalance !== undefined) {
        socket.emit("balance:update", { balance: result.newBalance });
      }
      if (callback) callback(result);
    },
  );

  socket.on(
    "tournament:unregister",
    async (data: { tournamentId: string }, callback?: (res: any) => void) => {
      const result = await tournamentService.unregister(
        data.tournamentId,
        auth.uid,
      );
      if (callback) callback(result);
    },
  );

  socket.on("tournament:subscribe", (data: { tournamentId: string }) => {
    tournamentService.subscribe(auth.uid, data.tournamentId);
    const t = tournamentService.get(data.tournamentId);
    if (t) socket.emit("tournament:state", t);
  });

  socket.on("tournament:unsubscribe", (data: { tournamentId: string }) => {
    tournamentService.unsubscribe(auth.uid, data.tournamentId);
  });
}
