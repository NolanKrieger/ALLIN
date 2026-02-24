// --- Server-side Team Service ---
// All Firestore CRUD for teams, chat, and invites using firebase-admin.

import admin from 'firebase-admin';
import { deductBuyIn } from './ChipService';

const db = () => admin.firestore();

// --- Constants ---
const TEAMS_COLLECTION = 'teams';
const TEAM_INVITES_COLLECTION = 'teamInvites';
const USERS_COLLECTION = 'users';
const CHAT_SUBCOLLECTION = 'chat';

const CREATE_TEAM_COST = 1_000_000;
const JOIN_TEAM_COST = 1_000;
const MAX_MEMBERS_DEFAULT = 50;
const MAX_CHAT_RETURN = 100;
const INVITE_EXPIRY_DAYS = 7;

// ============================================================================
// TEAM CRUD
// ============================================================================

/** Create a new team (transactional: check name uniqueness, deduct chips, write docs) */
export async function createTeam(
  uid: string,
  displayName: string,
  data: { name: string; description?: string; emblemIndex?: number; colorIndex?: number; isOpen?: boolean },
): Promise<Record<string, unknown>> {
  const name = data.name.trim();
  if (!name || name.length > 20) throw new Error('Team name must be 1-20 characters');

  // Check user not already in a team
  const userDoc = await db().collection(USERS_COLLECTION).doc(uid).get();
  if (userDoc.data()?.teamId) throw new Error('You must leave your current team before creating a new one');

  // Check name uniqueness
  const nameLower = name.toLowerCase();
  const existing = await db().collection(TEAMS_COLLECTION).where('nameLower', '==', nameLower).limit(1).get();
  if (!existing.empty) throw new Error('Team name is already taken');

  // Deduct chips
  const chipResult = await deductBuyIn(uid, CREATE_TEAM_COST);
  if (!chipResult.success) throw new Error(chipResult.error || 'Not enough chips to create a team');

  const teamRef = db().collection(TEAMS_COLLECTION).doc();
  const now = admin.firestore.FieldValue.serverTimestamp();

  const captain = {
    uid,
    displayName,
    rank: 'captain',
    joinedAt: Date.now(),
    totalWinnings: 0,
  };

  const teamData = {
    name,
    nameLower,
    description: (data.description || '').trim().slice(0, 200),
    emblemIndex: data.emblemIndex ?? 0,
    colorIndex: data.colorIndex ?? 0,
    captainId: uid,
    members: [captain],
    createdAt: now,
    maxMembers: MAX_MEMBERS_DEFAULT,
    isOpen: data.isOpen ?? true,
    memberCount: 1,
  };

  await teamRef.set(teamData);
  await db().collection(USERS_COLLECTION).doc(uid).set({ teamId: teamRef.id }, { merge: true });

  return { id: teamRef.id, ...teamData, createdAt: Date.now() };
}

/** Get a single team by ID */
export async function getTeam(teamId: string): Promise<Record<string, unknown> | null> {
  const doc = await db().collection(TEAMS_COLLECTION).doc(teamId).get();
  if (!doc.exists) return null;
  return { id: doc.id, ...serializeDoc(doc) };
}

/** Get all teams sorted by memberCount descending */
export async function getAllTeams(): Promise<Record<string, unknown>[]> {
  const snap = await db().collection(TEAMS_COLLECTION).orderBy('memberCount', 'desc').get();
  return snap.docs.map((d) => ({ id: d.id, ...serializeDoc(d) }));
}

/** Search teams by name prefix (uses nameLower range query) */
export async function searchTeams(query: string): Promise<Record<string, unknown>[]> {
  const q = query.toLowerCase().trim();
  if (!q) return getAllTeams();

  const end = q.slice(0, -1) + String.fromCharCode(q.charCodeAt(q.length - 1) + 1);
  const snap = await db()
    .collection(TEAMS_COLLECTION)
    .where('nameLower', '>=', q)
    .where('nameLower', '<', end)
    .orderBy('nameLower')
    .get();

  return snap.docs.map((d) => ({ id: d.id, ...serializeDoc(d) }));
}

/** Get the current user's team (via users/{uid}.teamId) */
export async function getUserTeam(uid: string): Promise<Record<string, unknown> | null> {
  const userDoc = await db().collection(USERS_COLLECTION).doc(uid).get();
  const teamId = userDoc.data()?.teamId as string | undefined;
  if (!teamId) return null;

  const team = await getTeam(teamId);
  if (!team) {
    // Stale teamId — clean up
    await db().collection(USERS_COLLECTION).doc(uid).update({ teamId: admin.firestore.FieldValue.delete() });
    return null;
  }
  return team;
}

/** Join an existing team */
export async function joinTeam(uid: string, displayName: string, teamId: string): Promise<void> {
  const teamRef = db().collection(TEAMS_COLLECTION).doc(teamId);

  await db().runTransaction(async (tx) => {
    const teamSnap = await tx.get(teamRef);
    if (!teamSnap.exists) throw new Error('Team not found');

    const team = teamSnap.data()!;
    const members = (team.members || []) as Array<Record<string, unknown>>;

    // Already a member — just repair index
    if (members.some((m) => m.uid === uid)) {
      tx.set(db().collection(USERS_COLLECTION).doc(uid), { teamId }, { merge: true });
      return;
    }

    // Check user not already in another team
    const userSnap = await tx.get(db().collection(USERS_COLLECTION).doc(uid));
    if (userSnap.data()?.teamId) throw new Error('You must leave your current team first');

    if (members.length >= (team.maxMembers || MAX_MEMBERS_DEFAULT)) throw new Error('Team is full');
    if (team.isOpen === false) throw new Error('Team is invite-only');

    members.push({ uid, displayName, rank: 'member', joinedAt: Date.now(), totalWinnings: 0 });
    tx.update(teamRef, { members, memberCount: members.length });
    tx.set(db().collection(USERS_COLLECTION).doc(uid), { teamId }, { merge: true });
  });

  // Deduct chips outside transaction (non-critical)
  await deductBuyIn(uid, JOIN_TEAM_COST);
}

/** Leave a team */
export async function leaveTeam(uid: string, teamId: string): Promise<void> {
  const teamRef = db().collection(TEAMS_COLLECTION).doc(teamId);
  const teamSnap = await teamRef.get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  const members = (team.members || []) as Array<Record<string, unknown>>;

  if (!members.some((m) => m.uid === uid)) throw new Error('You are not in this team');

  if (team.captainId === uid) {
    if (members.length > 1) throw new Error('Captain must transfer leadership before leaving');
    // Sole member — delete team
    await teamRef.delete();
    await db().collection(USERS_COLLECTION).doc(uid).update({ teamId: admin.firestore.FieldValue.delete() });
    return;
  }

  const updated = members.filter((m) => m.uid !== uid);
  await teamRef.update({ members: updated, memberCount: updated.length });
  await db().collection(USERS_COLLECTION).doc(uid).update({ teamId: admin.firestore.FieldValue.delete() });
}

/** Disband a team (captain only) */
export async function disbandTeam(uid: string, teamId: string): Promise<void> {
  const teamRef = db().collection(TEAMS_COLLECTION).doc(teamId);
  const teamSnap = await teamRef.get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  if (team.captainId !== uid) throw new Error('Only the captain can disband the team');

  const members = (team.members || []) as Array<Record<string, unknown>>;

  // Batch-clear teamId for all members
  const batch = db().batch();
  for (const m of members) {
    batch.update(db().collection(USERS_COLLECTION).doc(m.uid as string), {
      teamId: admin.firestore.FieldValue.delete(),
    });
  }
  batch.delete(teamRef);
  await batch.commit();
}

/** Update team fields (description, emblem, color, isOpen) */
export async function updateTeam(
  uid: string,
  teamId: string,
  fields: { description?: string; emblemIndex?: number; colorIndex?: number; isOpen?: boolean },
): Promise<void> {
  const teamSnap = await db().collection(TEAMS_COLLECTION).doc(teamId).get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  const members = (team.members || []) as Array<Record<string, unknown>>;
  const member = members.find((m) => m.uid === uid);
  if (!member) throw new Error('You are not in this team');

  const isCaptain = team.captainId === uid;
  const isOfficer = member.rank === 'officer' || isCaptain;

  // Permission checks per field
  const patch: Record<string, unknown> = {};

  if (fields.description !== undefined) {
    if (!isOfficer) throw new Error('Only officers and captain can update description');
    patch.description = fields.description.trim().slice(0, 200);
  }
  if (fields.emblemIndex !== undefined) {
    if (!isOfficer) throw new Error('Only officers and captain can update emblem');
    patch.emblemIndex = fields.emblemIndex;
  }
  if (fields.colorIndex !== undefined) {
    if (!isCaptain) throw new Error('Only captain can change team color');
    patch.colorIndex = fields.colorIndex;
  }
  if (fields.isOpen !== undefined) {
    if (!isCaptain) throw new Error('Only captain can change team privacy');
    patch.isOpen = fields.isOpen;
  }

  if (Object.keys(patch).length === 0) return;
  await db().collection(TEAMS_COLLECTION).doc(teamId).update(patch);
}

// ============================================================================
// MEMBER MANAGEMENT
// ============================================================================

/** Promote a member to officer (captain only) */
export async function promoteMember(uid: string, teamId: string, memberUid: string): Promise<void> {
  const teamRef = db().collection(TEAMS_COLLECTION).doc(teamId);
  const teamSnap = await teamRef.get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  if (team.captainId !== uid) throw new Error('Only captain can promote members');

  const members = (team.members || []) as Array<Record<string, unknown>>;
  const idx = members.findIndex((m) => m.uid === memberUid);
  if (idx === -1) throw new Error('Member not found');
  if (members[idx].rank !== 'member') throw new Error('Member is already an officer');

  members[idx] = { ...members[idx], rank: 'officer' };
  await teamRef.update({ members });
}

/** Demote an officer to member (captain only) */
export async function demoteMember(uid: string, teamId: string, memberUid: string): Promise<void> {
  const teamRef = db().collection(TEAMS_COLLECTION).doc(teamId);
  const teamSnap = await teamRef.get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  if (team.captainId !== uid) throw new Error('Only captain can demote members');

  const members = (team.members || []) as Array<Record<string, unknown>>;
  const idx = members.findIndex((m) => m.uid === memberUid);
  if (idx === -1) throw new Error('Member not found');
  if (members[idx].rank !== 'officer') throw new Error('Member is not an officer');

  members[idx] = { ...members[idx], rank: 'member' };
  await teamRef.update({ members });
}

/** Kick a member (captain/officer, with rank restrictions) */
export async function kickMember(uid: string, teamId: string, memberUid: string): Promise<void> {
  const teamRef = db().collection(TEAMS_COLLECTION).doc(teamId);
  const teamSnap = await teamRef.get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  const members = (team.members || []) as Array<Record<string, unknown>>;

  const actor = members.find((m) => m.uid === uid);
  if (!actor) throw new Error('You are not in this team');
  const isCaptain = team.captainId === uid;
  if (!isCaptain && actor.rank !== 'officer') throw new Error('Only officers and captain can kick members');

  const target = members.find((m) => m.uid === memberUid);
  if (!target) throw new Error('Member not found');
  if (target.rank === 'captain') throw new Error('Cannot kick the captain');
  if (target.rank === 'officer' && !isCaptain) throw new Error('Only captain can kick officers');

  const updated = members.filter((m) => m.uid !== memberUid);
  await teamRef.update({ members: updated, memberCount: updated.length });
  await db().collection(USERS_COLLECTION).doc(memberUid).update({ teamId: admin.firestore.FieldValue.delete() });
}

/** Transfer captaincy to another member */
export async function transferCaptaincy(uid: string, teamId: string, newCaptainUid: string): Promise<void> {
  const teamRef = db().collection(TEAMS_COLLECTION).doc(teamId);
  const teamSnap = await teamRef.get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  if (team.captainId !== uid) throw new Error('Only captain can transfer leadership');

  const members = (team.members || []) as Array<Record<string, unknown>>;
  if (!members.some((m) => m.uid === newCaptainUid)) throw new Error('Member not found');

  const updated = members.map((m) => {
    if (m.uid === uid) return { ...m, rank: 'officer' };
    if (m.uid === newCaptainUid) return { ...m, rank: 'captain' };
    return m;
  });

  await teamRef.update({ captainId: newCaptainUid, members: updated });
}

// ============================================================================
// TEAM CHAT
// ============================================================================

/** Get chat messages for a team (last N, ordered by timestamp) */
export async function getChatMessages(teamId: string): Promise<Record<string, unknown>[]> {
  const snap = await db()
    .collection(TEAMS_COLLECTION)
    .doc(teamId)
    .collection(CHAT_SUBCOLLECTION)
    .orderBy('timestamp', 'desc')
    .limit(MAX_CHAT_RETURN)
    .get();

  // Return in chronological order
  return snap.docs.reverse().map((d) => ({ id: d.id, ...serializeDoc(d) }));
}

/** Send a chat message */
export async function sendChatMessage(
  uid: string,
  displayName: string,
  teamId: string,
  message: string,
): Promise<Record<string, unknown>> {
  const msg = message.trim();
  if (!msg) throw new Error('Message cannot be empty');
  if (msg.length > 500) throw new Error('Message too long');

  const ref = db().collection(TEAMS_COLLECTION).doc(teamId).collection(CHAT_SUBCOLLECTION).doc();
  const data = {
    senderUid: uid,
    senderName: displayName,
    message: msg,
    timestamp: Date.now(),
  };

  await ref.set(data);
  return { id: ref.id, ...data };
}

// ============================================================================
// TEAM INVITES
// ============================================================================

/** Get pending invites for a user */
export async function getPendingInvites(uid: string): Promise<Record<string, unknown>[]> {
  const now = Date.now();
  const snap = await db()
    .collection(TEAM_INVITES_COLLECTION)
    .where('toUserId', '==', uid)
    .where('status', '==', 'pending')
    .get();

  return snap.docs
    .map((d) => ({ id: d.id, ...serializeDoc(d) }) as Record<string, unknown>)
    .filter((inv) => {
      const expires = inv['expiresAt'] as number | undefined;
      return !expires || expires > now;
    });
}

/** Send a team invite */
export async function sendTeamInvite(
  uid: string,
  displayName: string,
  data: { teamId: string; toUserId: string },
): Promise<Record<string, unknown>> {
  const teamSnap = await db().collection(TEAMS_COLLECTION).doc(data.teamId).get();
  if (!teamSnap.exists) throw new Error('Team not found');

  const team = teamSnap.data()!;
  const members = (team.members || []) as Array<Record<string, unknown>>;

  const actor = members.find((m) => m.uid === uid);
  if (!actor) throw new Error('You are not in this team');
  if (actor.rank !== 'officer' && actor.rank !== 'captain') {
    throw new Error('Only officers and captain can invite members');
  }

  if (members.length >= (team.maxMembers || MAX_MEMBERS_DEFAULT)) throw new Error('Team is full');
  if (members.some((m) => m.uid === data.toUserId)) throw new Error('Player is already in the team');

  // Check target user isn't already in a team
  const targetUser = await db().collection(USERS_COLLECTION).doc(data.toUserId).get();
  if (targetUser.data()?.teamId) throw new Error('Player is already in a team');

  const now = Date.now();
  const ref = db().collection(TEAM_INVITES_COLLECTION).doc();
  const invite = {
    teamId: data.teamId,
    teamName: team.name as string,
    teamEmblem: team.emblemIndex !== undefined ? String(team.emblemIndex) : '0',
    fromUserId: uid,
    fromUsername: displayName,
    toUserId: data.toUserId,
    createdAt: now,
    expiresAt: now + INVITE_EXPIRY_DAYS * 24 * 60 * 60 * 1000,
    status: 'pending',
  };

  await ref.set(invite);
  return { id: ref.id, ...invite };
}

/** Accept a team invite */
export async function acceptTeamInvite(uid: string, displayName: string, inviteId: string): Promise<void> {
  const inviteRef = db().collection(TEAM_INVITES_COLLECTION).doc(inviteId);
  const inviteSnap = await inviteRef.get();
  if (!inviteSnap.exists) throw new Error('Invite not found');

  const invite = inviteSnap.data()!;
  if (invite.toUserId !== uid) throw new Error('This invite is not for you');
  if (invite.status !== 'pending') throw new Error('Invite is no longer pending');

  const expires = invite.expiresAt as number;
  if (expires && Date.now() > expires) throw new Error('Invite has expired');

  // Check user not in a team already
  const userDoc = await db().collection(USERS_COLLECTION).doc(uid).get();
  if (userDoc.data()?.teamId) throw new Error('You must leave your current team first');

  // Join the team
  await joinTeam(uid, displayName, invite.teamId as string);

  // Mark invite as accepted
  await inviteRef.update({ status: 'accepted' });
}

/** Decline a team invite */
export async function declineTeamInvite(uid: string, inviteId: string): Promise<void> {
  const inviteRef = db().collection(TEAM_INVITES_COLLECTION).doc(inviteId);
  const inviteSnap = await inviteRef.get();
  if (!inviteSnap.exists) throw new Error('Invite not found');

  const invite = inviteSnap.data()!;
  if (invite.toUserId !== uid) throw new Error('This invite is not for you');

  await inviteRef.update({ status: 'declined' });
}

// ============================================================================
// HELPERS
// ============================================================================

/** Serialize a Firestore document, converting Timestamps to epoch millis */
function serializeDoc(doc: admin.firestore.DocumentSnapshot): Record<string, unknown> {
  const data = doc.data() || {};
  const result: Record<string, unknown> = {};

  for (const [key, value] of Object.entries(data)) {
    if (value instanceof admin.firestore.Timestamp) {
      result[key] = value.toMillis();
    } else if (Array.isArray(value)) {
      result[key] = value.map((item) =>
        item instanceof admin.firestore.Timestamp ? item.toMillis() : item,
      );
    } else {
      result[key] = value;
    }
  }

  return result;
}
