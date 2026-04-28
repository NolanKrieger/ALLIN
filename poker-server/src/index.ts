import http from "http";
import { Server } from "socket.io";
import { createAdapter } from "@socket.io/redis-adapter";
import { env } from "./environment";
import {
  initFirebaseAdmin,
  authMiddleware,
  getSocketAuth,
} from "./auth/tokenVerifier";
import { RoomManager } from "./rooms/RoomManager";
import { Matchmaker } from "./rooms/Matchmaker";
import { TurnTimerManager } from "./engine/TurnTimer";
import { handleTurnTimeout } from "./engine/GameEngine";
import { getClientState, getPlayerCards, getShowdownCards } from "./rooms/Room";
import { setupConnectionHandler } from "./socket/connectionHandler";
import { registerRoomEvents } from "./socket/roomEvents";
import { registerGameEvents } from "./socket/gameEvents";
import { registerLobbyEvents } from "./socket/lobbyEvents";
import { registerTournamentEvents } from "./socket/tournamentEvents";
import { TournamentService } from "./services/TournamentService";
import { GamePhase, RoomStatus } from "./types";
import { handleSngCompletion } from "./services/EloService";
import { creditChips } from "./services/ChipService";
import { isBot } from "./engine/BotAI";
import { decideBotAction } from "./engine/BotAI";
import { processAction } from "./engine/GameEngine";
import { sanitizeDisplayName } from "./middleware/Validator";
import { usernameRegistry } from "./services/UsernameRegistry";
import {
  registerUser,
  loginUser,
  refreshIdToken,
  isUsernameTaken,
} from "./services/AuthProxy";
import { handleTeamRoutes } from "./routes/teamRoutes";
import {
  getRedisClient,
  createRedisSubscriber,
  closeRedis,
} from "./services/RedisClient";

// Initialize Firebase Admin
initFirebaseAdmin();

/** Read JSON body from an incoming request */
function readBody(req: http.IncomingMessage): Promise<Record<string, unknown>> {
  return new Promise((resolve, reject) => {
    let data = "";
    req.on("data", (chunk) => {
      data += chunk;
    });
    req.on("end", () => {
      try {
        resolve(JSON.parse(data));
      } catch {
        reject(new Error("Invalid JSON"));
      }
    });
    req.on("error", reject);
  });
}

/** Send a JSON response */
function jsonResponse(
  res: http.ServerResponse,
  status: number,
  body: unknown,
): void {
  res.writeHead(status, { "Content-Type": "application/json" });
  res.end(JSON.stringify(body));
}

// Create HTTP server
const server = http.createServer(async (req, res) => {
  // CORS headers for all API routes
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader(
    "Access-Control-Allow-Methods",
    "GET, POST, PATCH, DELETE, OPTIONS",
  );
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization");

  if (req.method === "OPTIONS") {
    res.writeHead(204);
    res.end();
    return;
  }

  if (req.url === "/health") {
    const stats = await roomManager.getStats();
    jsonResponse(res, 200, { status: "ok", rooms: stats });
    return;
  }

  // ─── Check username availability ───────────────────────────────
  if (req.url?.startsWith("/api/check-username") && req.method === "GET") {
    const url = new URL(req.url, `http://${req.headers.host}`);
    const name = url.searchParams.get("name")?.trim();

    if (!name || name.length < 3 || name.length > 20) {
      jsonResponse(res, 400, { available: false, error: "Invalid username" });
      return;
    }

    const localTaken = !usernameRegistry.isAvailable(name);
    const firestoreTaken = await isUsernameTaken(name);
    jsonResponse(res, 200, { available: !localTaken && !firestoreTaken });
    return;
  }

  // ─── Register new account ─────────────────────────────────────
  if (req.url === "/api/register" && req.method === "POST") {
    try {
      const body = await readBody(req);
      const username = (body.username as string)?.trim();
      const password = body.password as string;

      if (!username || username.length < 3 || username.length > 20) {
        jsonResponse(res, 400, { error: "Username must be 3-20 characters" });
        return;
      }
      if (!password || password.length < 6) {
        jsonResponse(res, 400, {
          error: "Password must be at least 6 characters",
        });
        return;
      }
      if (!/^[a-zA-Z0-9_]+$/.test(username)) {
        jsonResponse(res, 400, {
          error: "Only letters, numbers, and underscores allowed",
        });
        return;
      }

      if (
        !usernameRegistry.isAvailable(username) ||
        (await isUsernameTaken(username))
      ) {
        jsonResponse(res, 409, { error: "Username already taken" });
        return;
      }

      const result = await registerUser(username, password);
      usernameRegistry.register(username);

      jsonResponse(res, 201, {
        uid: result.uid,
        idToken: result.idToken,
        refreshToken: result.refreshToken,
        displayName: result.displayName,
      });
    } catch (e: any) {
      const msg = e.message || "Registration failed";
      const status = msg.includes("EMAIL_EXISTS") ? 409 : 500;
      jsonResponse(res, status, {
        error: msg.includes("EMAIL_EXISTS") ? "Username already taken" : msg,
      });
    }
    return;
  }

  // ─── Login ─────────────────────────────────────────────────────
  if (req.url === "/api/login" && req.method === "POST") {
    try {
      const body = await readBody(req);
      const username = (body.username as string)?.trim();
      const password = body.password as string;

      if (!username || !password) {
        jsonResponse(res, 400, { error: "Username and password required" });
        return;
      }

      const result = await loginUser(username, password);
      usernameRegistry.register(username);

      jsonResponse(res, 200, {
        uid: result.uid,
        idToken: result.idToken,
        refreshToken: result.refreshToken,
        displayName: result.displayName,
      });
    } catch (e: any) {
      const msg = e.message || "Login failed";
      const status =
        msg.includes("INVALID") || msg.includes("NOT_FOUND") ? 401 : 500;
      jsonResponse(res, status, { error: "Invalid username or password" });
    }
    return;
  }

  // ─── Refresh token ─────────────────────────────────────────────
  if (req.url === "/api/refresh-token" && req.method === "POST") {
    try {
      const body = await readBody(req);
      const token = body.refreshToken as string;

      if (!token) {
        jsonResponse(res, 400, { error: "Refresh token required" });
        return;
      }

      const result = await refreshIdToken(token);
      jsonResponse(res, 200, {
        idToken: result.idToken,
        refreshToken: result.refreshToken,
      });
    } catch (e: any) {
      jsonResponse(res, 401, { error: "Token refresh failed" });
    }
    return;
  }

  // ─── Team API routes ─────────────────────────────────────────
  if (
    req.url?.startsWith("/api/teams") &&
    handleTeamRoutes(req, res, readBody, jsonResponse)
  ) {
    return;
  }

  // ─── IAP receipt verification stub ────────────────────────────
  // TODO: wire to Apple App Store (verifyReceipt) and Google Play Developer API.
  // For now, accept the receipt, log it, and trust client-side crediting.
  if (req.url === "/api/iap/verify" && req.method === "POST") {
    try {
      const body = await readBody(req);
      const platform = body.platform as string;
      const productId = body.productId as string;
      const receipt = body.receipt as string;

      if (!platform || !productId || !receipt) {
        jsonResponse(res, 400, {
          valid: false,
          error: "platform, productId, receipt required",
        });
        return;
      }

      console.log(
        `[IAP] Receipt received: platform=${platform} product=${productId} len=${receipt.length}`,
      );
      jsonResponse(res, 200, { valid: true, productId });
    } catch (e: any) {
      jsonResponse(res, 400, {
        valid: false,
        error: e.message || "bad request",
      });
    }
    return;
  }

  res.writeHead(404);
  res.end("Not found");
});

// CORS configuration
const ALLOWED_ORIGINS_PRODUCTION = [
  "https://allincardgame.com",
  "https://www.allincardgame.com",
];

function getCorsOrigin(): string[] | boolean {
  if (env.nodeEnv === "production") {
    const extraOrigins =
      env.corsOrigin !== "*"
        ? env.corsOrigin.split(",").map((o) => o.trim())
        : [];
    return [...ALLOWED_ORIGINS_PRODUCTION, ...extraOrigins];
  }
  return env.corsOrigin === "*" ? true : env.corsOrigin.split(",");
}

// Create Socket.IO server
const io = new Server(server, {
  cors: {
    origin: getCorsOrigin(),
    methods: ["GET", "POST"],
  },
  pingInterval: 10000,
  pingTimeout: 5000,
});

// --- Redis adapter for multi-instance scaling ---
const pubClient = getRedisClient();
if (pubClient) {
  const subClient = createRedisSubscriber();
  if (subClient) {
    io.adapter(createAdapter(pubClient, subClient));
    console.log("[Server] Socket.IO Redis adapter enabled");
  }
}

// Core services
const roomManager = new RoomManager();
const matchmaker = new Matchmaker(roomManager);
const tournamentService = new TournamentService(roomManager);

// Turn timer manager
const turnTimerManager = new TurnTimerManager(async (roomId: string) => {
  const room = await roomManager.getRoom(roomId);
  if (!room) return;

  const updated = handleTurnTimeout(room);
  await roomManager.setRoom(updated);
  await broadcastRoom(roomId);

  if (
    updated.phase === GamePhase.Showdown ||
    updated.status === RoomStatus.Finished
  ) {
    turnTimerManager.clearTimer(roomId);
    const showdownCards = getShowdownCards(updated);
    io.to(roomId).emit("game:showdown", showdownCards);
    checkSngCompletionFromIo(roomId, updated);
    if (updated.tournamentId) {
      tournamentService
        .handlePostHand(roomId)
        .catch((e) => console.error(`[Tournament] handlePostHand error:`, e));
    }
  } else if (updated.currentTurnPlayerId) {
    turnTimerManager.startTimer(roomId, updated.turnTimeLimit);
    scheduleBotTurnIfNeeded(roomId);
  }
});

/** Run a bot's turn after a small random delay if it's their turn */
function scheduleBotTurnIfNeeded(roomId: string): void {
  void (async () => {
    const room = await roomManager.getRoom(roomId);
    if (!room || !room.currentTurnPlayerId) return;
    const botUid = room.currentTurnPlayerId;
    if (!isBot(botUid)) return;

    const delay = Math.floor(Math.random() * 3000) + 1000;
    setTimeout(async () => {
      const fresh = await roomManager.getRoom(roomId);
      if (!fresh || fresh.currentTurnPlayerId !== botUid) return;
      const decision = decideBotAction(fresh, botUid);
      const updated = processAction(
        fresh,
        botUid,
        decision.action,
        decision.raiseAmount,
      );
      await roomManager.setRoom(updated);
      await broadcastRoom(roomId);
      if (
        updated.phase === GamePhase.Showdown ||
        updated.status === RoomStatus.Finished
      ) {
        turnTimerManager.clearTimer(roomId);
        io.to(roomId).emit("game:showdown", getShowdownCards(updated));
        checkSngCompletionFromIo(roomId, updated);
        if (updated.tournamentId) {
          tournamentService
            .handlePostHand(roomId)
            .catch((e) =>
              console.error(`[Tournament] handlePostHand error:`, e),
            );
        }
      } else if (updated.currentTurnPlayerId) {
        turnTimerManager.startTimer(roomId, updated.turnTimeLimit);
        scheduleBotTurnIfNeeded(roomId);
      }
    }, delay);
  })();
}

/** Send each player their hole cards in a room */
function sendPrivateCardsToRoom(roomId: string): void {
  void (async () => {
    const room = await roomManager.getRoom(roomId);
    if (!room) return;
    const socketsInRoom = io.sockets.adapter.rooms.get(roomId);
    if (!socketsInRoom) return;
    for (const sid of socketsInRoom) {
      const s = io.sockets.sockets.get(sid);
      if (!s) continue;
      const sAuth = (s.data as any).auth;
      if (!sAuth) continue;
      const cards = getPlayerCards(room, sAuth.uid);
      if (cards.length > 0) s.emit("game:your_cards", cards);
    }
  })();
}

/** Check for SNG completion from the io/timer context */
function checkSngCompletionFromIo(
  roomId: string,
  room: import("./types").RoomState,
): void {
  if (room.tournamentId) return;
  if (room.gameType !== "sitandgo") return;
  if (room.status !== RoomStatus.Finished) return;

  const playersWithChips = room.players.filter((p) => p.chips > 0);
  if (playersWithChips.length > 1) return;

  handleSngCompletion(room)
    .then((result) => {
      if (!result) return;

      const winner = playersWithChips[0];
      if (winner && !winner.uid.startsWith("bot_")) {
        creditChips(winner.uid, winner.chips).catch((e) => {
          console.error(`[SNG] Failed to credit winner chips:`, e);
        });
      }

      const resultsPayload = {
        roomId,
        placements: result.placements.map((p) => ({
          uid: p.uid,
          displayName: p.displayName,
          place: p.place,
          chips: p.chips,
          oldElo: p.oldElo,
          newElo: p.newElo,
          eloDelta: p.eloDelta,
        })),
      };

      io.to(roomId).emit("sng:results", resultsPayload);

      const eliminatedUids = new Set(
        (room.eliminatedPlayers ?? []).map((ep) => ep.uid),
      );
      if (eliminatedUids.size > 0) {
        for (const [, s] of io.sockets.sockets) {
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

/** Broadcast room state to all connected clients in the room */
async function broadcastRoom(roomId: string): Promise<void> {
  const room = await roomManager.getRoom(roomId);
  if (!room) return;

  const clientState = getClientState(room);
  io.to(roomId).emit("game:state", clientState);
}

// Wire tournament broadcaster
tournamentService.setBroadcaster({
  emitToTournament: (tournamentId, event, payload) => {
    const t = tournamentService.get(tournamentId);
    if (!t) return;
    const uids = new Set(t.players.map((p) => p.uid));
    for (const [, s] of io.sockets.sockets) {
      const sAuth = (s.data as any)?.auth;
      if (sAuth?.uid && uids.has(sAuth.uid)) {
        s.emit(event, payload);
      }
    }
  },
  emitToUser: (uid, event, payload) => {
    for (const [, s] of io.sockets.sockets) {
      const sAuth = (s.data as any)?.auth;
      if (sAuth?.uid === uid) {
        s.emit(event, payload);
      }
    }
  },
  emitGlobal: (event, payload) => io.emit(event, payload),
  startTurnTimer: (roomId, seconds) =>
    turnTimerManager.startTimer(roomId, seconds),
  clearTurnTimer: (roomId) => turnTimerManager.clearTimer(roomId),
  broadcastRoom,
  sendPrivateCardsToRoom,
  scheduleBotTurnIfNeeded,
});

// Seed default tournaments at startup and refresh every 30 min
tournamentService.seedDefaults();
setInterval(() => tournamentService.seedDefaults(), 30 * 60 * 1000);

// Auth middleware
io.use(authMiddleware);

// Sanitize displayName after auth completes
io.use((socket, next) => {
  const auth = (socket.data as any).auth;
  if (auth && auth.displayName) {
    auth.displayName = sanitizeDisplayName(auth.displayName);
  }
  next();
});

// Connection handler
setupConnectionHandler(
  io,
  roomManager,
  (roomId) => turnTimerManager.clearTimer(roomId),
  broadcastRoom,
);

// Per-socket event handlers
io.on("connection", (socket) => {
  registerRoomEvents(socket, roomManager, broadcastRoom, (roomId, seconds) => {
    turnTimerManager.startTimer(roomId, seconds);
  });

  registerGameEvents(
    socket,
    roomManager,
    broadcastRoom,
    (roomId, seconds) => turnTimerManager.startTimer(roomId, seconds),
    (roomId) => turnTimerManager.clearTimer(roomId),
    (roomId) => tournamentService.handlePostHand(roomId),
  );

  registerLobbyEvents(socket, roomManager, matchmaker, broadcastRoom);

  registerTournamentEvents(socket, tournamentService);

  socket.on("disconnect", () => {
    const auth = (socket.data as any).auth;
    if (auth?.uid) tournamentService.unsubscribeAll(auth.uid);
  });
});

// Start server
server.listen(env.port, () => {
  console.log(`[Server] ALLIN Poker Server running on port ${env.port}`);
  console.log(`[Server] Environment: ${env.nodeEnv}`);
  console.log(`[Server] CORS origin: ${env.corsOrigin}`);
  console.log(`[Server] Turn time limit: ${env.turnTimeLimit}s`);
  console.log(
    `[Server] Redis: ${env.redisUrl ? "connected" : "disabled (in-memory mode)"}`,
  );

  if (env.nodeEnv !== "production") {
    console.warn(
      "[Server] WARNING: Running in development mode. Do NOT use in production!",
    );
    if (env.devAuthEnabled) {
      console.warn(
        "[Server] WARNING: DEV_AUTH_ENABLED=true - raw uid/displayName auth is active",
      );
    }
  }
});

// Graceful shutdown
process.on("SIGTERM", async () => {
  console.log("[Server] SIGTERM received, shutting down...");
  turnTimerManager.clearAll();
  await roomManager.destroy();
  await closeRedis();
  server.close(() => process.exit(0));
});

process.on("SIGINT", async () => {
  console.log("[Server] SIGINT received, shutting down...");
  turnTimerManager.clearAll();
  await roomManager.destroy();
  await closeRedis();
  server.close(() => process.exit(0));
});
