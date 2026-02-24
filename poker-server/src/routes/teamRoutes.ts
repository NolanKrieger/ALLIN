// --- HTTP route handler for /api/teams/* ---
// Bearer token auth via firebase-admin, delegates to TeamService.

import http from 'http';
import admin from 'firebase-admin';
import * as TeamService from '../services/TeamService';

type Req = http.IncomingMessage;
type Res = http.ServerResponse;
type ReadBodyFn = (req: Req) => Promise<Record<string, unknown>>;
type JsonResponseFn = (res: Res, status: number, body: unknown) => void;

// ============================================================================
// AUTH HELPER
// ============================================================================

interface AuthInfo {
  uid: string;
  displayName: string;
}

/** Extract uid + displayName from Bearer token */
async function authenticate(req: Req): Promise<AuthInfo> {
  const authHeader = req.headers['authorization'];
  if (!authHeader?.startsWith('Bearer ')) {
    throw Object.assign(new Error('Missing or invalid Authorization header'), { status: 401 });
  }

  const token = authHeader.slice(7);
  try {
    const decoded = await admin.auth().verifyIdToken(token);
    return {
      uid: decoded.uid,
      displayName: decoded.name || decoded.email?.split('@')[0] || `Player${decoded.uid.substring(0, 4)}`,
    };
  } catch {
    throw Object.assign(new Error('Invalid or expired token'), { status: 401 });
  }
}

// ============================================================================
// ROUTE HANDLER
// ============================================================================

/**
 * Handle all /api/teams/* routes.
 * Returns true if the route was matched, false otherwise.
 */
export function handleTeamRoutes(
  req: Req,
  res: Res,
  readBody: ReadBodyFn,
  jsonResponse: JsonResponseFn,
): boolean {
  const url = new URL(req.url || '', `http://${req.headers.host}`);
  const path = url.pathname;
  const method = req.method || 'GET';

  if (!path.startsWith('/api/teams')) return false;

  // Async handler — catch errors and return JSON
  const handle = async () => {
    const auth = await authenticate(req);

    // ─── Routes without :teamId ────────────────────────────────────

    // POST /api/teams — create team
    if (path === '/api/teams' && method === 'POST') {
      const body = await readBody(req);
      const team = await TeamService.createTeam(auth.uid, auth.displayName, {
        name: body.name as string,
        description: body.description as string | undefined,
        emblemIndex: body.emblemIndex as number | undefined,
        colorIndex: body.colorIndex as number | undefined,
        isOpen: body.isOpen as boolean | undefined,
      });
      return jsonResponse(res, 201, team);
    }

    // GET /api/teams — list all teams
    if (path === '/api/teams' && method === 'GET') {
      const teams = await TeamService.getAllTeams();
      return jsonResponse(res, 200, teams);
    }

    // GET /api/teams/search?q=...
    if (path === '/api/teams/search' && method === 'GET') {
      const q = url.searchParams.get('q') || '';
      const teams = await TeamService.searchTeams(q);
      return jsonResponse(res, 200, teams);
    }

    // GET /api/teams/my-team
    if (path === '/api/teams/my-team' && method === 'GET') {
      const team = await TeamService.getUserTeam(auth.uid);
      return jsonResponse(res, 200, team);
    }

    // GET /api/teams/invites
    if (path === '/api/teams/invites' && method === 'GET') {
      const invites = await TeamService.getPendingInvites(auth.uid);
      return jsonResponse(res, 200, invites);
    }

    // POST /api/teams/invites
    if (path === '/api/teams/invites' && method === 'POST') {
      const body = await readBody(req);
      const invite = await TeamService.sendTeamInvite(auth.uid, auth.displayName, {
        teamId: body.teamId as string,
        toUserId: body.toUserId as string,
      });
      return jsonResponse(res, 201, invite);
    }

    // ─── Invite actions: /api/teams/invites/:id/(accept|decline) ───

    const inviteActionMatch = path.match(/^\/api\/teams\/invites\/([^/]+)\/(accept|decline)$/);
    if (inviteActionMatch && method === 'POST') {
      const [, inviteId, action] = inviteActionMatch;
      if (action === 'accept') {
        await TeamService.acceptTeamInvite(auth.uid, auth.displayName, inviteId);
      } else {
        await TeamService.declineTeamInvite(auth.uid, inviteId);
      }
      return jsonResponse(res, 200, { ok: true });
    }

    // ─── Routes with :teamId ───────────────────────────────────────

    const teamIdMatch = path.match(/^\/api\/teams\/([^/]+)(?:\/(.*))?$/);
    if (!teamIdMatch) {
      return jsonResponse(res, 404, { error: 'Not found' });
    }

    const teamId = teamIdMatch[1];
    const subPath = teamIdMatch[2] || '';

    // GET /api/teams/:teamId
    if (!subPath && method === 'GET') {
      const team = await TeamService.getTeam(teamId);
      if (!team) return jsonResponse(res, 404, { error: 'Team not found' });
      return jsonResponse(res, 200, team);
    }

    // PATCH /api/teams/:teamId
    if (!subPath && method === 'PATCH') {
      const body = await readBody(req);
      await TeamService.updateTeam(auth.uid, teamId, {
        description: body.description as string | undefined,
        emblemIndex: body.emblemIndex as number | undefined,
        colorIndex: body.colorIndex as number | undefined,
        isOpen: body.isOpen as boolean | undefined,
      });
      return jsonResponse(res, 200, { ok: true });
    }

    // DELETE /api/teams/:teamId
    if (!subPath && method === 'DELETE') {
      await TeamService.disbandTeam(auth.uid, teamId);
      return jsonResponse(res, 200, { ok: true });
    }

    // POST /api/teams/:teamId/join
    if (subPath === 'join' && method === 'POST') {
      await TeamService.joinTeam(auth.uid, auth.displayName, teamId);
      return jsonResponse(res, 200, { ok: true });
    }

    // POST /api/teams/:teamId/leave
    if (subPath === 'leave' && method === 'POST') {
      await TeamService.leaveTeam(auth.uid, teamId);
      return jsonResponse(res, 200, { ok: true });
    }

    // GET /api/teams/:teamId/chat
    if (subPath === 'chat' && method === 'GET') {
      const messages = await TeamService.getChatMessages(teamId);
      return jsonResponse(res, 200, messages);
    }

    // POST /api/teams/:teamId/chat
    if (subPath === 'chat' && method === 'POST') {
      const body = await readBody(req);
      const msg = await TeamService.sendChatMessage(auth.uid, auth.displayName, teamId, body.message as string);
      return jsonResponse(res, 201, msg);
    }

    // POST /api/teams/:teamId/members/:uid/promote
    const memberActionMatch = subPath.match(/^members\/([^/]+)\/(promote|demote|kick)$/);
    if (memberActionMatch && method === 'POST') {
      const [, memberUid, action] = memberActionMatch;
      if (action === 'promote') await TeamService.promoteMember(auth.uid, teamId, memberUid);
      else if (action === 'demote') await TeamService.demoteMember(auth.uid, teamId, memberUid);
      else await TeamService.kickMember(auth.uid, teamId, memberUid);
      return jsonResponse(res, 200, { ok: true });
    }

    // POST /api/teams/:teamId/transfer/:uid
    const transferMatch = subPath.match(/^transfer\/([^/]+)$/);
    if (transferMatch && method === 'POST') {
      await TeamService.transferCaptaincy(auth.uid, teamId, transferMatch[1]);
      return jsonResponse(res, 200, { ok: true });
    }

    jsonResponse(res, 404, { error: 'Not found' });
  };

  // Execute async handler, catch errors
  handle().catch((err: any) => {
    const status = err.status || 400;
    const message = err.message || 'Internal server error';
    console.error(`[TeamRoutes] ${method} ${path} → ${status}: ${message}`);
    jsonResponse(res, status, { error: message });
  });

  return true;
}
