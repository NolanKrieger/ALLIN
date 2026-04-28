import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/tournament.dart';
import 'socket_service.dart';

/// Convenience wrapper around SocketService for tournament features.
class TournamentService {
  static final TournamentService _instance = TournamentService._internal();
  factory TournamentService() => _instance;
  TournamentService._internal();

  final SocketService _socket = SocketService();

  Stream<Tournament> get stateStream => _socket.tournamentStateStream;
  Stream<void> get listChangedStream => _socket.tournamentListChangedStream;
  Stream<Map<String, dynamic>> get seatedStream => _socket.tournamentSeatedStream;
  Stream<Map<String, dynamic>> get movedStream => _socket.tournamentMovedStream;
  Stream<Map<String, dynamic>> get blindUpStream => _socket.tournamentBlindUpStream;
  Stream<Map<String, dynamic>> get eliminatedStream => _socket.tournamentEliminatedStream;
  Stream<Map<String, dynamic>> get startedStream => _socket.tournamentStartedStream;
  Stream<Map<String, dynamic>> get finishedStream => _socket.tournamentFinishedStream;

  /// Fetch the list of upcoming and running tournaments.
  Future<List<TournamentSummary>> list() async {
    try {
      final res = await _socket.listTournaments();
      if (res['success'] != true) return [];
      final list = res['tournaments'] as List<dynamic>? ?? [];
      return list
          .map((e) =>
              TournamentSummary.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      debugPrint('[TournamentService] list failed: $e');
      return [];
    }
  }

  /// Fetch a tournament's full state and subscribe for updates.
  Future<Tournament?> get(String tournamentId) async {
    try {
      final res = await _socket.getTournament(tournamentId);
      if (res['success'] != true) return null;
      final raw = res['tournament'] as Map?;
      if (raw == null) return null;
      return Tournament.fromJson(Map<String, dynamic>.from(raw));
    } catch (e) {
      debugPrint('[TournamentService] get failed: $e');
      return null;
    }
  }

  /// Register the current user for a tournament.
  Future<({bool success, String? error})> register(
    String tournamentId, {
    int? avatarIndex,
    bool fillBots = false,
  }) async {
    try {
      final res = await _socket.registerTournament(
        tournamentId,
        avatarIndex: avatarIndex,
        fillBots: fillBots,
      );
      return (
        success: res['success'] == true,
        error: res['error'] as String?,
      );
    } catch (e) {
      return (success: false, error: e.toString());
    }
  }

  /// Unregister the current user from a tournament.
  Future<({bool success, String? error})> unregister(
    String tournamentId,
  ) async {
    try {
      final res = await _socket.unregisterTournament(tournamentId);
      return (
        success: res['success'] == true,
        error: res['error'] as String?,
      );
    } catch (e) {
      return (success: false, error: e.toString());
    }
  }

  void subscribe(String tournamentId) =>
      _socket.subscribeTournament(tournamentId);
  void unsubscribe(String tournamentId) =>
      _socket.unsubscribeTournament(tournamentId);
}
