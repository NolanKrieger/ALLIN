import http from 'http';
import { Server } from 'socket.io';
import { env } from './environment';
import { initFirebaseAdmin, authMiddleware, getSocketAuth } from './auth/tokenVerifier';
import { RoomManager } from './rooms/RoomManager';
import { Matchmaker } from './rooms/Matchmaker';
import { TurnTimerManager } from './engine/TurnTimer';
import { handleTurnTimeout } from './engine/GameEngine';
import { getClientState, getPlayerCards, getShowdownCards } from './rooms/Room';
import { setupConnectionHandler } from './socket/connectionHandler';
import { registerRoomEvents } from './socket/roomEvents';
import { registerGameEvents } from './socket/gameEvents';
import { registerLobbyEvents } from './socket/lobbyEvents';
import { GamePhase, RoomStatus } from './types';
import { handleSngCompletion } from './services/EloService';
import { creditChips } from './services/ChipService';
import { sanitizeDisplayName } from './middleware/Validator';
import { usernameRegistry } from './services/UsernameRegistry';
import { registerUser, loginUser, refreshIdToken, isUsernameTaken } from './services/AuthProxy';
import { handleTeamRoutes } from './routes/teamRoutes';

// Initialize Firebase Admin
initFirebaseAdmin();

/** Read JSON body from an incoming request */
function readBody(req: http.IncomingMessage): Promise<Record<string, unknown>> {
  return new Promise((resolve, reject) => {
    let data = '';
    req.on('data', (chunk) => { data += chunk; });
    req.on('end', () => {
      try { resolve(JSON.parse(data)); }
      catch { reject(new Error('Invalid JSON')); }
    });
    req.on('error', reject);
  });
}

/** Send a JSON response */
function jsonResponse(res: http.ServerResponse, status: number, body: unknown): void {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(body));
}

// Create HTTP server
const server = http.createServer(async (req, res) => {
  // CORS headers for all API routes
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PATCH, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    res.end();
    return;
  }

  if (req.url === '/health') {
    jsonResponse(res, 200, { status: 'ok', rooms: roomManager.getStats() });
    return;
  }

  // ─── Check username availability ───────────────────────────────
  if (req.url?.startsWith('/api/check-username') && req.method === 'GET') {
    const url = new URL(req.url, `http://${req.headers.host}`);
    const name = url.searchParams.get('name')?.trim();

    if (!name || name.length < 3 || name.length > 20) {
      jsonResponse(res, 400, { available: false, error: 'Invalid username' });
      return;
    }

    // Check local registry AND Firestore
    const localTaken = !usernameRegistry.isAvailable(name);
    const firestoreTaken = await isUsernameTaken(name);
    jsonResponse(res, 200, { available: !localTaken && !firestoreTaken });
    return;
  }

  // ─── Register new account ─────────────────────────────────────
  if (req.url === '/api/register' && req.method === 'POST') {
    try {
      const body = await readBody(req);
      const username = (body.username as string)?.trim();
      const password = body.password as string;

      if (!username || username.length < 3 || username.length > 20) {
        jsonResponse(res, 400, { error: 'Username must be 3-20 characters' });
        return;
      }
      if (!password || password.length < 6) {
        jsonResponse(res, 400, { error: 'Password must be at least 6 characters' });
        return;
      }
      if (!/^[a-zA-Z0-9_]+$/.test(username)) {
        jsonResponse(res, 400, { error: 'Only letters, numbers, and underscores allowed' });
        return;
      }

      // Check availability
      if (!usernameRegistry.isAvailable(username) || await isUsernameTaken(username)) {
        jsonResponse(res, 409, { error: 'Username already taken' });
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
      const msg = e.message || 'Registration failed';
      const status = msg.includes('EMAIL_EXISTS') ? 409 : 500;
      jsonResponse(res, status, { error: msg.includes('EMAIL_EXISTS') ? 'Username already taken' : msg });
    }
    return;
  }

  // ─── Login ─────────────────────────────────────────────────────
  if (req.url === '/api/login' && req.method === 'POST') {
    try {
      const body = await readBody(req);
      const username = (body.username as string)?.trim();
      const password = body.password as string;

      if (!username || !password) {
        jsonResponse(res, 400, { error: 'Username and password required' });
        return;
      }

      const result = await loginUser(username, password);

      // Register in local registry if not already there
      usernameRegistry.register(username);

      jsonResponse(res, 200, {
        uid: result.uid,
        idToken: result.idToken,
        refreshToken: result.refreshToken,
        displayName: result.displayName,
      });
    } catch (e: any) {
      const msg = e.message || 'Login failed';
      const status = msg.includes('INVALID') || msg.includes('NOT_FOUND') ? 401 : 500;
      jsonResponse(res, status, { error: 'Invalid username or password' });
    }
    return;
  }

  // ─── Refresh token ─────────────────────────────────────────────
  if (req.url === '/api/refresh-token' && req.method === 'POST') {
    try {
      const body = await readBody(req);
      const token = body.refreshToken as string;

      if (!token) {
        jsonResponse(res, 400, { error: 'Refresh token required' });
        return;
      }

      const result = await refreshIdToken(token);
      jsonResponse(res, 200, {
        idToken: result.idToken,
        refreshToken: result.refreshToken,
      });
    } catch (e: any) {
      jsonResponse(res, 401, { error: 'Token refresh failed' });
    }
    return;
  }

  // ─── Team API routes ─────────────────────────────────────────
  if (req.url?.startsWith('/api/teams') && handleTeamRoutes(req, res, readBody, jsonResponse)) {
    return;
  }

  res.writeHead(404);
  res.end('Not found');
});

// CORS configuration
const ALLOWED_ORIGINS_PRODUCTION = [
  'https://allincardgame.com',
  'https://www.allincardgame.com',
];

function getCorsOrigin(): string[] | boolean {
  if (env.nodeEnv === 'production') {
    // In production, restrict to allowed origins (plus any in CORS_ORIGIN env var)
    const extraOrigins = env.corsOrigin !== '*' ? env.corsOrigin.split(',').map(o => o.trim()) : [];
    return [...ALLOWED_ORIGINS_PRODUCTION, ...extraOrigins];
  }
  // In development, allow all origins
  return env.corsOrigin === '*' ? true : env.corsOrigin.split(',');
}

// Create Socket.IO server
const io = new Server(server, {
  cors: {
    origin: getCorsOrigin(),
    methods: ['GET', 'POST'],
  },
  pingInterval: 10000,
  pingTimeout: 5000,
});

// Core services
const roomManager = new RoomManager();
const matchmaker = new Matchmaker(roomManager);

// Turn timer manager
const turnTimerManager = new TurnTimerManager((roomId: string) => {
  const room = roomManager.getRoom(roomId);
  if (!room) return;

  const updated = handleTurnTimeout(room);
  roomManager.setRoom(updated);
  broadcastRoom(roomId);

  if (updated.phase === GamePhase.Showdown || updated.status === RoomStatus.Finished) {
    turnTimerManager.clearTimer(roomId);
    // Send showdown cards
    const showdownCards = getShowdownCards(updated);
    io.to(roomId).emit('game:showdown', showdownCards);
    // Check for SNG completion
    checkSngCompletionFromIo(roomId, updated);
  } else if (updated.currentTurnPlayerId) {
    // Start timer for next player
    turnTimerManager.startTimer(roomId, updated.turnTimeLimit);

    // If next is a bot, handled by gameEvents bot scheduler
    const { isBot } = require('./engine/BotAI');
    if (isBot(updated.currentTurnPlayerId)) {
      // Trigger bot action via internal mechanism
      const { decideBotAction } = require('./engine/BotAI');
      const { processAction } = require('./engine/GameEngine');
      const delay = Math.floor(Math.random() * 3000) + 1000;
      setTimeout(() => {
        const freshRoom = roomManager.getRoom(roomId);
        if (!freshRoom || freshRoom.currentTurnPlayerId !== updated.currentTurnPlayerId) return;
        const decision = decideBotAction(freshRoom, updated.currentTurnPlayerId!);
        const botUpdated = processAction(freshRoom, updated.currentTurnPlayerId!, decision.action, decision.raiseAmount);
        roomManager.setRoom(botUpdated);
        broadcastRoom(roomId);
        if (botUpdated.phase === GamePhase.Showdown || botUpdated.status === RoomStatus.Finished) {
          turnTimerManager.clearTimer(roomId);
          io.to(roomId).emit('game:showdown', getShowdownCards(botUpdated));
          checkSngCompletionFromIo(roomId, botUpdated);
        } else if (botUpdated.currentTurnPlayerId) {
          turnTimerManager.startTimer(roomId, botUpdated.turnTimeLimit);
        }
      }, delay);
    }
  }
});

/** Check for SNG completion from the io/timer context (no socket reference needed) */
function checkSngCompletionFromIo(roomId: string, room: import('./types').RoomState): void {
  if (room.gameType !== 'sitandgo') return;
  if (room.status !== RoomStatus.Finished) return;

  const playersWithChips = room.players.filter(p => p.chips > 0);
  if (playersWithChips.length > 1) return;

  handleSngCompletion(room).then(result => {
    if (!result) return;

    // Credit winner's chips to Firestore
    const winner = playersWithChips[0];
    if (winner && !winner.uid.startsWith('bot_')) {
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
    io.to(roomId).emit('sng:results', resultsPayload);

    // Also emit to eliminated players who left the room but are still connected
    const eliminatedUids = new Set((room.eliminatedPlayers ?? []).map(ep => ep.uid));
    if (eliminatedUids.size > 0) {
      for (const [, s] of io.sockets.sockets) {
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

/** Broadcast room state to all connected clients in the room */
function broadcastRoom(roomId: string): void {
  const room = roomManager.getRoom(roomId);
  if (!room) return;

  const clientState = getClientState(room);
  io.to(roomId).emit('game:state', clientState);
}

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
io.on('connection', (socket) => {
  registerRoomEvents(socket, roomManager, broadcastRoom, (roomId, seconds) => {
    turnTimerManager.startTimer(roomId, seconds);
  });

  registerGameEvents(
    socket,
    roomManager,
    broadcastRoom,
    (roomId, seconds) => turnTimerManager.startTimer(roomId, seconds),
    (roomId) => turnTimerManager.clearTimer(roomId),
  );

  registerLobbyEvents(socket, roomManager, matchmaker, broadcastRoom);
});

// Start server
server.listen(env.port, () => {
  console.log(`[Server] ALLIN Poker Server running on port ${env.port}`);
  console.log(`[Server] Environment: ${env.nodeEnv}`);
  console.log(`[Server] CORS origin: ${env.corsOrigin}`);
  console.log(`[Server] Turn time limit: ${env.turnTimeLimit}s`);

  if (env.nodeEnv !== 'production') {
    console.warn('[Server] WARNING: Running in development mode. Do NOT use in production!');
    if (env.devAuthEnabled) {
      console.warn('[Server] WARNING: DEV_AUTH_ENABLED=true - raw uid/displayName auth is active');
    }
  }
});

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('[Server] SIGTERM received, shutting down...');
  turnTimerManager.clearAll();
  await roomManager.destroy();
  server.close(() => process.exit(0));
});

process.on('SIGINT', async () => {
  console.log('[Server] SIGINT received, shutting down...');
  turnTimerManager.clearAll();
  await roomManager.destroy();
  server.close(() => process.exit(0));
});
