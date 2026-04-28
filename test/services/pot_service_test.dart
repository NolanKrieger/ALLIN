import 'package:flutter_test/flutter_test.dart';
import 'package:allin/models/playing_card.dart';
import 'package:allin/models/game_player.dart';
import 'package:allin/services/hand_evaluator.dart';
import 'package:allin/services/pot_service.dart';

PlayingCard card(String rank, String suit) => PlayingCard(rank: rank, suit: suit);

GamePlayer mkPlayer({
  required String uid,
  int chips = 0,
  int totalContributed = 0,
  bool hasFolded = false,
  List<PlayingCard> cards = const [],
}) =>
    GamePlayer(
      uid: uid,
      displayName: uid,
      chips: chips,
      cards: cards,
      hasFolded: hasFolded,
      totalContributed: totalContributed,
    );

int chipsOf(List<GamePlayer> players, String uid) =>
    players.firstWhere((p) => p.uid == uid).chips;

void main() {
  group('PotService.distributePots', () {
    setUp(() => HandEvaluator.clearCache());

    final board = [card('K', '♦'), card('Q', '♣'), card('J', '♠'), card('9', '♥'), card('2', '♣')];

    test('walkover: only active player collects total pot', () {
      final players = [
        mkPlayer(uid: 'a', chips: 100, totalContributed: 50, cards: [card('2', '♦'), card('3', '♦')]),
        mkPlayer(uid: 'b', chips: 200, totalContributed: 50, hasFolded: true, cards: [card('A', '♠'), card('A', '♥')]),
      ];
      final result = PotService.distributePots(players, board, 100);
      expect(chipsOf(result, 'a'), 200);
      expect(chipsOf(result, 'b'), 200);
    });

    test('single winner, no side pots', () {
      final players = [
        mkPlayer(uid: 'a', chips: 0, totalContributed: 0, cards: [card('A', '♠'), card('A', '♥')]),
        mkPlayer(uid: 'b', chips: 0, totalContributed: 0, cards: [card('3', '♦'), card('4', '♦')]),
      ];
      final result = PotService.distributePots(players, board, 200);
      expect(chipsOf(result, 'a'), 200);
      expect(chipsOf(result, 'b'), 0);
    });

    test('split pot with remainder gives extra chip to first winner', () {
      final splitBoard = [card('K', '♠'), card('Q', '♠'), card('J', '♦'), card('9', '♥'), card('2', '♣')];
      final players = [
        mkPlayer(uid: 'a', chips: 0, totalContributed: 0, cards: [card('A', '♦'), card('A', '♣')]),
        mkPlayer(uid: 'b', chips: 0, totalContributed: 0, cards: [card('A', '♥'), card('A', '♠')]),
      ];
      final result = PotService.distributePots(players, splitBoard, 101);
      expect(chipsOf(result, 'a'), 51);
      expect(chipsOf(result, 'b'), 50);
    });

    test('short stack all-in wins main pot only; side pot goes to next best', () {
      final sideBoard = [card('A', '♠'), card('A', '♥'), card('K', '♣'), card('7', '♦'), card('2', '♠')];
      final players = [
        mkPlayer(uid: 'a', chips: 0, totalContributed: 100, cards: [card('A', '♦'), card('A', '♣')]), // quad aces
        mkPlayer(uid: 'b', chips: 0, totalContributed: 300, cards: [card('K', '♠'), card('K', '♥')]), // KKK AA
        mkPlayer(uid: 'c', chips: 0, totalContributed: 300, cards: [card('7', '♣'), card('7', '♠')]), // 777 AA
      ];
      final result = PotService.distributePots(players, sideBoard, 700);
      // Main pot: 100 * 3 = 300 -> a (quads)
      // Side pot: 200 * 2 = 400 -> b (kings full beats sevens full)
      expect(chipsOf(result, 'a'), 300);
      expect(chipsOf(result, 'b'), 400);
      expect(chipsOf(result, 'c'), 0);
    });

    test('short stack loses both: main and side go to stronger hand', () {
      final sideBoard = [card('K', '♠'), card('K', '♥'), card('Q', '♣'), card('7', '♦'), card('2', '♠')];
      final players = [
        mkPlayer(uid: 'a', chips: 0, totalContributed: 100, cards: [card('3', '♦'), card('4', '♦')]), // high card
        mkPlayer(uid: 'b', chips: 0, totalContributed: 300, cards: [card('K', '♦'), card('K', '♣')]), // quad kings
        mkPlayer(uid: 'c', chips: 0, totalContributed: 300, cards: [card('Q', '♦'), card('Q', '♠')]), // Qs full of Ks
      ];
      final result = PotService.distributePots(players, sideBoard, 700);
      // Main pot: 300 -> b (quads)
      // Side pot: 400 -> b (quads beats full house)
      expect(chipsOf(result, 'a'), 0);
      expect(chipsOf(result, 'b'), 700);
      expect(chipsOf(result, 'c'), 0);
    });
  });
}
