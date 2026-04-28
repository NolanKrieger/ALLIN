// --- TeamService: Firestore SDK (non-Windows) + HTTP API (Windows) ---
// Dual-path pattern matching UserService/FriendsService.

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../config/socket_config.dart';
import '../models/team.dart';
import 'auth_service.dart';
import 'user_preferences.dart';
import 'user_service.dart';

class TeamService {
  static const int createTeamCost = 1000000;
  static const int joinTeamCost = 1000;

  static bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  // --- Lazy Firebase initialization (non-Windows only) ---
  FirebaseFirestore? _firestore;
  FirebaseAuth? _auth;

  FirebaseFirestore get _firestoreInstance {
    _firestore ??= FirebaseFirestore.instance;
    return _firestore!;
  }

  FirebaseAuth get _authInstance {
    _auth ??= FirebaseAuth.instance;
    return _auth!;
  }

  CollectionReference get _teamsCol => _firestoreInstance.collection('teams');
  CollectionReference get _invitesCol => _firestoreInstance.collection('teamInvites');
  CollectionReference get _usersCol => _firestoreInstance.collection('users');

  // --- Auth helpers ---

  String? get currentUserId {
    if (_isWindows) return UserPreferences.cachedUid;
    return _authInstance.currentUser?.uid;
  }

  String get currentUserName {
    final saved = UserPreferences.username;
    if (saved.isNotEmpty) return saved;
    if (_isWindows) return 'Player';
    final user = _authInstance.currentUser;
    if (user != null) {
      if (user.displayName != null && user.displayName!.isNotEmpty) return user.displayName!;
      if (user.email != null && user.email!.isNotEmpty) return user.email!.split('@').first;
      return 'Player${user.uid.substring(0, 4).toUpperCase()}';
    }
    return 'Player';
  }

  /// Get a Bearer token for Windows HTTP requests
  Future<String> _getBearerToken() async {
    if (!_isWindows) {
      final token = await _authInstance.currentUser?.getIdToken();
      if (token == null) throw Exception('Not authenticated');
      return token;
    }
    final token = await AuthService().refreshIdToken();
    if (token == null) throw Exception('Not authenticated — please log in again');
    return token;
  }

  /// Server base URL for HTTP API
  String get _serverUrl => SocketConfig.serverUrl;

  // ============================================================================
  // HTTP HELPERS (Windows path)
  // ============================================================================

  Future<dynamic> _httpGet(String path) async {
    final token = await _getBearerToken();
    final response = await http.get(
      Uri.parse('$_serverUrl$path'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode >= 400) {
      final body = jsonDecode(response.body);
      throw Exception(body['error'] ?? 'Request failed');
    }
    return jsonDecode(response.body);
  }

  Future<dynamic> _httpPost(String path, [Map<String, dynamic>? body]) async {
    final token = await _getBearerToken();
    final response = await http.post(
      Uri.parse('$_serverUrl$path'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: body != null ? jsonEncode(body) : null,
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode >= 400) {
      final decoded = jsonDecode(response.body);
      throw Exception(decoded['error'] ?? 'Request failed');
    }
    return jsonDecode(response.body);
  }

  Future<dynamic> _httpPatch(String path, Map<String, dynamic> body) async {
    final token = await _getBearerToken();
    final response = await http.patch(
      Uri.parse('$_serverUrl$path'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode >= 400) {
      final decoded = jsonDecode(response.body);
      throw Exception(decoded['error'] ?? 'Request failed');
    }
    return jsonDecode(response.body);
  }

  Future<dynamic> _httpDelete(String path) async {
    final token = await _getBearerToken();
    final response = await http.delete(
      Uri.parse('$_serverUrl$path'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode >= 400) {
      final decoded = jsonDecode(response.body);
      throw Exception(decoded['error'] ?? 'Request failed');
    }
    return jsonDecode(response.body);
  }

  // ============================================================================
  // TEAM CRUD
  // ============================================================================

  Future<Team> createTeam({
    required String name,
    String description = '',
    int emblemIndex = 0,
    int colorIndex = 0,
    bool isOpen = true,
  }) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in to create a team');

    final currentChips = UserPreferences.chips;
    if (currentChips < createTeamCost) {
      throw Exception(
          'Need ${_formatChips(createTeamCost)} chips to create a team (you have ${_formatChips(currentChips)})');
    }

    if (_isWindows) {
      final data = await _httpPost('/api/teams', {
        'name': name,
        'description': description,
        'emblemIndex': emblemIndex,
        'colorIndex': colorIndex,
        'isOpen': isOpen,
      });
      // Sync chip balance after server deduction
      final newChips = currentChips - createTeamCost;
      await UserPreferences.setChips(newChips);
      return Team.fromJson(Map<String, dynamic>.from(data as Map));
    }

    // --- Firestore path ---
    final existingTeam = await getUserTeam();
    if (existingTeam != null) throw Exception('You must leave your current team before creating a new one');

    if (name.trim().isEmpty) throw Exception('Team name cannot be empty');
    if (name.length > 20) throw Exception('Team name must be 20 characters or less');

    final nameTaken = await isTeamNameTaken(name.trim());
    if (nameTaken) throw Exception('Team name is already taken');

    // Deduct chips first
    final deducted = await UserService().spendChips(createTeamCost);
    if (!deducted) throw Exception('Failed to deduct chips for team creation');

    final teamRef = _teamsCol.doc();
    final captain = TeamMember(
      uid: userId,
      displayName: currentUserName,
      rank: 'captain',
      joinedAt: DateTime.now(),
    );

    final team = Team(
      id: teamRef.id,
      name: name.trim(),
      description: description.trim(),
      emblemIndex: emblemIndex,
      colorIndex: colorIndex,
      captainId: userId,
      members: [captain],
      createdAt: DateTime.now(),
      isOpen: isOpen,
    );

    try {
      await teamRef.set({
        ...team.toJson(),
        'nameLower': name.trim().toLowerCase(),
        'memberCount': 1,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _saveUserTeamId(teamRef.id);
    } catch (e) {
      // Refund on failure
      await UserService().addChips(createTeamCost);
      rethrow;
    }

    return team.copyWith(id: teamRef.id);
  }

  Future<void> joinTeam(String teamId) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in to join a team');

    if (_isWindows) {
      await _httpPost('/api/teams/$teamId/join');
      final newChips = UserPreferences.chips - joinTeamCost;
      await UserPreferences.setChips(newChips > 0 ? newChips : 0);
      return;
    }

    // --- Firestore path ---
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');

    if (team.isMember(userId)) {
      await _saveUserTeamId(teamId);
      return;
    }

    final existingTeam = await getUserTeam();
    if (existingTeam != null) throw Exception('You must leave your current team first');

    final currentChips = UserPreferences.chips;
    if (currentChips < joinTeamCost) {
      throw Exception(
          'Need ${_formatChips(joinTeamCost)} chips to join a team (you have ${_formatChips(currentChips)})');
    }

    if (team.isFull) throw Exception('Team is full');

    final newMember = TeamMember(
      uid: userId,
      displayName: currentUserName,
      rank: 'member',
      joinedAt: DateTime.now(),
    );

    final updatedMembers = [...team.members, newMember];

    await _teamsCol.doc(teamId).update({
      'members': updatedMembers.map((m) => m.toJson()).toList(),
      'memberCount': updatedMembers.length,
    });

    final deducted = await UserService().spendChips(joinTeamCost);
    if (!deducted) {
      // Rollback
      final rollback = updatedMembers.where((m) => m.uid != userId).toList();
      await _teamsCol.doc(teamId).update({
        'members': rollback.map((m) => m.toJson()).toList(),
        'memberCount': rollback.length,
      });
      throw Exception('Failed to deduct chips for joining team');
    }

    await _saveUserTeamId(teamId);
  }

  Future<void> leaveTeam(String teamId) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');

    if (_isWindows) {
      await _httpPost('/api/teams/$teamId/leave');
      return;
    }

    // --- Firestore path ---
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isMember(userId)) throw Exception('You are not in this team');

    if (team.isCaptain(userId)) {
      if (team.members.length > 1) {
        throw Exception('Captain must transfer leadership before leaving');
      } else {
        await _teamsCol.doc(teamId).delete();
        await _clearUserTeamId();
        return;
      }
    }

    final updatedMembers = team.members.where((m) => m.uid != userId).toList();
    await _teamsCol.doc(teamId).update({
      'members': updatedMembers.map((m) => m.toJson()).toList(),
      'memberCount': updatedMembers.length,
    });
    await _clearUserTeamId();
  }

  Future<void> disbandTeam(String teamId) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');

    if (_isWindows) {
      await _httpDelete('/api/teams/$teamId');
      return;
    }

    // --- Firestore path ---
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isCaptain(userId)) throw Exception('Only the captain can disband the team');

    final batch = _firestoreInstance.batch();
    for (final member in team.members) {
      batch.update(_usersCol.doc(member.uid), {'teamId': FieldValue.delete()});
    }
    batch.delete(_teamsCol.doc(teamId));
    await batch.commit();
  }

  Future<Team?> getTeam(String teamId) async {
    if (_isWindows) {
      final data = await _httpGet('/api/teams/$teamId');
      if (data == null) return null;
      return Team.fromJson(Map<String, dynamic>.from(data as Map));
    }

    final doc = await _teamsCol.doc(teamId).get();
    if (!doc.exists) return null;
    return Team.fromJson(doc.data() as Map<String, dynamic>, doc.id);
  }

  Future<Team?> getUserTeam() async {
    final userId = currentUserId;
    if (userId == null) return null;

    if (_isWindows) {
      final data = await _httpGet('/api/teams/my-team');
      if (data == null) return null;
      return Team.fromJson(Map<String, dynamic>.from(data as Map));
    }

    // Check user doc for teamId
    final userDoc = await _usersCol.doc(userId).get();
    final userData = userDoc.data() as Map<String, dynamic>?;
    final teamId = userData?['teamId'] as String?;

    if (teamId != null) {
      final team = await getTeam(teamId);
      if (team != null) return team;
      // Stale index — clear it
      await _clearUserTeamId();
    }

    // Fallback: scan all teams
    try {
      final allTeams = await getAllTeams();
      for (final team in allTeams) {
        if (team.isMember(userId)) {
          await _saveUserTeamId(team.id);
          return team;
        }
      }
    } catch (_) {}

    return null;
  }

  Future<bool> isTeamNameTaken(String name) async {
    if (_isWindows) {
      final teams = await searchTeams(name);
      return teams.any((t) => t.name.toLowerCase() == name.toLowerCase());
    }

    final snap = await _teamsCol
        .where('nameLower', isEqualTo: name.toLowerCase())
        .limit(1)
        .get();
    return snap.docs.isNotEmpty;
  }

  Future<List<Team>> searchTeams(String query) async {
    if (_isWindows) {
      final data = await _httpGet('/api/teams/search?q=${Uri.encodeComponent(query)}');
      return (data as List).map((d) => Team.fromJson(Map<String, dynamic>.from(d as Map))).toList();
    }

    // Firestore range query on nameLower
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return getAllTeams();

    final end = q.substring(0, q.length - 1) +
        String.fromCharCode(q.codeUnitAt(q.length - 1) + 1);

    final snap = await _teamsCol
        .where('nameLower', isGreaterThanOrEqualTo: q)
        .where('nameLower', isLessThan: end)
        .orderBy('nameLower')
        .get();

    return snap.docs
        .map((d) => Team.fromJson(d.data() as Map<String, dynamic>, d.id))
        .toList();
  }

  Future<List<Team>> getAllTeams() async {
    if (_isWindows) {
      final data = await _httpGet('/api/teams');
      return (data as List).map((d) => Team.fromJson(Map<String, dynamic>.from(d as Map))).toList();
    }

    final snap = await _teamsCol.orderBy('memberCount', descending: true).get();
    return snap.docs
        .map((d) => Team.fromJson(d.data() as Map<String, dynamic>, d.id))
        .toList();
  }

  /// Watch team updates — Firestore snapshots (non-Windows) or HTTP polling (Windows)
  Stream<Team?> watchTeam(String teamId) {
    if (_isWindows) {
      return Stream.periodic(const Duration(seconds: 2)).asyncMap((_) => getTeam(teamId));
    }

    return _teamsCol.doc(teamId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return Team.fromJson(doc.data() as Map<String, dynamic>, doc.id);
    });
  }

  // ============================================================================
  // TEAM MANAGEMENT
  // ============================================================================

  Future<void> updateDescription(String teamId, String description) async {
    if (description.length > 200) throw Exception('Description must be 200 characters or less');

    if (_isWindows) {
      await _httpPatch('/api/teams/$teamId', {'description': description.trim()});
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isOfficer(userId)) throw Exception('Only officers and captain can update description');
    await _teamsCol.doc(teamId).update({'description': description.trim()});
  }

  Future<void> updateEmblem(String teamId, int emblemIndex) async {
    if (_isWindows) {
      await _httpPatch('/api/teams/$teamId', {'emblemIndex': emblemIndex});
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isOfficer(userId)) throw Exception('Only officers and captain can update emblem');
    await _teamsCol.doc(teamId).update({'emblemIndex': emblemIndex});
  }

  Future<void> updateColor(String teamId, int colorIndex) async {
    if (_isWindows) {
      await _httpPatch('/api/teams/$teamId', {'colorIndex': colorIndex});
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isCaptain(userId)) throw Exception('Only captain can change team color');
    await _teamsCol.doc(teamId).update({'colorIndex': colorIndex});
  }

  Future<void> updateIsOpen(String teamId, bool isOpen) async {
    if (_isWindows) {
      await _httpPatch('/api/teams/$teamId', {'isOpen': isOpen});
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isCaptain(userId)) throw Exception('Only captain can change team privacy');
    await _teamsCol.doc(teamId).update({'isOpen': isOpen});
  }

  Future<void> promoteMember(String teamId, String memberUid) async {
    if (_isWindows) {
      await _httpPost('/api/teams/$teamId/members/$memberUid/promote');
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isCaptain(userId)) throw Exception('Only captain can promote members');

    final idx = team.members.indexWhere((m) => m.uid == memberUid);
    if (idx == -1) throw Exception('Member not found');
    if (team.members[idx].rank != 'member') throw Exception('Member is already an officer');

    final updated = List<TeamMember>.from(team.members);
    updated[idx] = updated[idx].copyWith(rank: 'officer');
    await _teamsCol.doc(teamId).update({'members': updated.map((m) => m.toJson()).toList()});
  }

  Future<void> demoteMember(String teamId, String memberUid) async {
    if (_isWindows) {
      await _httpPost('/api/teams/$teamId/members/$memberUid/demote');
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isCaptain(userId)) throw Exception('Only captain can demote members');

    final idx = team.members.indexWhere((m) => m.uid == memberUid);
    if (idx == -1) throw Exception('Member not found');
    if (team.members[idx].rank != 'officer') throw Exception('Member is not an officer');

    final updated = List<TeamMember>.from(team.members);
    updated[idx] = updated[idx].copyWith(rank: 'member');
    await _teamsCol.doc(teamId).update({'members': updated.map((m) => m.toJson()).toList()});
  }

  Future<void> kickMember(String teamId, String memberUid) async {
    if (_isWindows) {
      await _httpPost('/api/teams/$teamId/members/$memberUid/kick');
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isOfficer(userId)) throw Exception('Only officers and captain can kick members');

    final member = team.members.firstWhere(
      (m) => m.uid == memberUid,
      orElse: () => throw Exception('Member not found'),
    );

    if (member.rank == 'captain') throw Exception('Cannot kick the captain');
    if (member.rank == 'officer' && !team.isCaptain(userId)) {
      throw Exception('Only captain can kick officers');
    }

    final updated = team.members.where((m) => m.uid != memberUid).toList();
    await _teamsCol.doc(teamId).update({
      'members': updated.map((m) => m.toJson()).toList(),
      'memberCount': updated.length,
    });

    // Clear kicked user's teamId
    await _usersCol.doc(memberUid).update({'teamId': FieldValue.delete()});
  }

  Future<void> transferCaptaincy(String teamId, String newCaptainUid) async {
    if (_isWindows) {
      await _httpPost('/api/teams/$teamId/transfer/$newCaptainUid');
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isCaptain(userId)) throw Exception('Only captain can transfer leadership');

    if (!team.members.any((m) => m.uid == newCaptainUid)) throw Exception('Member not found');

    final updated = team.members.map((m) {
      if (m.uid == userId) return m.copyWith(rank: 'officer');
      if (m.uid == newCaptainUid) return m.copyWith(rank: 'captain');
      return m;
    }).toList();

    await _teamsCol.doc(teamId).update({
      'captainId': newCaptainUid,
      'members': updated.map((m) => m.toJson()).toList(),
    });
  }

  // ============================================================================
  // TEAM CHAT
  // ============================================================================

  Future<void> sendChatMessage(String teamId, String message) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    if (message.trim().isEmpty) return;
    if (message.length > 500) throw Exception('Message too long');

    if (_isWindows) {
      await _httpPost('/api/teams/$teamId/chat', {'message': message.trim()});
      return;
    }

    final chatRef = _teamsCol.doc(teamId).collection('chat').doc();
    await chatRef.set({
      'senderUid': userId,
      'senderName': currentUserName,
      'message': message.trim(),
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<List<TeamChatMessage>> getChatMessages(String teamId) async {
    if (_isWindows) {
      final data = await _httpGet('/api/teams/$teamId/chat');
      return (data as List)
          .map((d) => TeamChatMessage.fromJson(Map<String, dynamic>.from(d as Map)))
          .toList();
    }

    final snap = await _teamsCol
        .doc(teamId)
        .collection('chat')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .get();

    final messages = snap.docs
        .map((d) => TeamChatMessage.fromJson(d.data(), d.id))
        .toList()
        .reversed
        .toList();

    return messages;
  }

  /// Watch chat messages — Firestore snapshots or HTTP polling
  Stream<List<TeamChatMessage>> watchChatMessages(String teamId) {
    if (_isWindows) {
      return Stream.periodic(const Duration(milliseconds: 500))
          .asyncMap((_) => getChatMessages(teamId));
    }

    return _teamsCol
        .doc(teamId)
        .collection('chat')
        .orderBy('timestamp', descending: false)
        .limitToLast(100)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => TeamChatMessage.fromJson(d.data(), d.id))
            .toList());
  }

  // ============================================================================
  // TEAM INVITES
  // ============================================================================

  Future<void> sendTeamInvite(String teamId, String toUserId) async {
    if (_isWindows) {
      await _httpPost('/api/teams/invites', {'teamId': teamId, 'toUserId': toUserId});
      return;
    }

    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');

    final team = await getTeam(teamId);
    if (team == null) throw Exception('Team not found');
    if (!team.isOfficer(userId)) throw Exception('Only officers and captain can invite members');
    if (team.isFull) throw Exception('Team is full');
    if (team.isMember(toUserId)) throw Exception('This player is already in the team');

    final invite = TeamInvite(
      id: '',
      teamId: teamId,
      teamName: team.name,
      teamEmblem: team.emblem,
      fromUserId: userId,
      fromUsername: currentUserName,
      toUserId: toUserId,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(days: 7)),
    );

    await _invitesCol.add({
      ...invite.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch,
      'status': 'pending',
    });
  }

  Future<List<TeamInvite>> getPendingInvites() async {
    final userId = currentUserId;
    if (userId == null) return [];

    if (_isWindows) {
      final data = await _httpGet('/api/teams/invites');
      return (data as List)
          .map((d) => TeamInvite.fromJson(Map<String, dynamic>.from(d as Map)))
          .toList();
    }

    final snap = await _invitesCol
        .where('toUserId', isEqualTo: userId)
        .where('status', isEqualTo: 'pending')
        .get();

    return snap.docs
        .map((d) => TeamInvite.fromJson(d.data() as Map<String, dynamic>, d.id))
        .where((i) => !i.isExpired)
        .toList();
  }

  Future<void> acceptTeamInvite(TeamInvite invite) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');
    if (invite.toUserId != userId) throw Exception('This invite is not for you');

    if (_isWindows) {
      await _httpPost('/api/teams/invites/${invite.id}/accept');
      final newChips = UserPreferences.chips - joinTeamCost;
      await UserPreferences.setChips(newChips > 0 ? newChips : 0);
      return;
    }

    final existingTeam = await getUserTeam();
    if (existingTeam != null) throw Exception('You must leave your current team first');

    final currentChips = UserPreferences.chips;
    if (currentChips < joinTeamCost) {
      throw Exception('Need ${_formatChips(joinTeamCost)} chips to join a team');
    }

    final team = await getTeam(invite.teamId);
    if (team == null) throw Exception('Team no longer exists');
    if (team.isFull) throw Exception('Team is now full');

    final newMember = TeamMember(
      uid: userId,
      displayName: currentUserName,
      rank: 'member',
      joinedAt: DateTime.now(),
    );

    final updatedMembers = [...team.members, newMember];
    await _teamsCol.doc(invite.teamId).update({
      'members': updatedMembers.map((m) => m.toJson()).toList(),
      'memberCount': updatedMembers.length,
    });

    await UserService().spendChips(joinTeamCost);
    await _saveUserTeamId(invite.teamId);

    // Mark invite as accepted
    await _invitesCol.doc(invite.id).update({'status': 'accepted'});
  }

  Future<void> declineTeamInvite(TeamInvite invite) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in');

    if (_isWindows) {
      await _httpPost('/api/teams/invites/${invite.id}/decline');
      return;
    }

    await _invitesCol.doc(invite.id).update({'status': 'declined'});
  }

  // ============================================================================
  // HELPERS
  // ============================================================================

  String _formatChips(int amount) {
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}M';
    if (amount >= 1000) return '${(amount / 1000).toStringAsFixed(0)}K';
    return amount.toString();
  }

  Future<void> _saveUserTeamId(String teamId) async {
    final userId = currentUserId;
    if (userId == null) return;
    if (_isWindows) return; // Server handles this
    await _usersCol.doc(userId).set({'teamId': teamId}, SetOptions(merge: true));
  }

  Future<void> _clearUserTeamId() async {
    final userId = currentUserId;
    if (userId == null) return;
    if (_isWindows) return; // Server handles this
    await _usersCol.doc(userId).update({'teamId': FieldValue.delete()});
  }
}
