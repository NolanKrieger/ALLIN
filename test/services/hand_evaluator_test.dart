import 'package:flutter_test/flutter_test.dart';
import 'package:allin/models/playing_card.dart';
import 'package:allin/models/game_player.dart';
import 'package:allin/services/hand_evaluator.dart';

PlayingCard card(String rank, String suit) => PlayingCard(rank: rank, suit: suit);

GamePlayer player(String uid, List<PlayingCard> cards, {bool folded = false}) =>
    GamePlayer(uid: uid, displayName: uid, chips: 1000, cards: cards, hasFolded: folded);

void main() {
  group('HandEvaluator', () {
    setUp(() => HandEvaluator.clearCache());

    test('royal flush', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('A', '♠'), card('K', '♠')],
        [card('Q', '♠'), card('J', '♠'), card('10', '♠'), card('3', '♥'), card('2', '♦')],
      );
      expect(hand.rank, HandRank.royalFlush);
    });

    test('straight flush, king high', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('K', '♠'), card('Q', '♠')],
        [card('J', '♠'), card('10', '♠'), card('9', '♠'), card('3', '♥'), card('2', '♦')],
      );
      expect(hand.rank, HandRank.straightFlush);
      expect(hand.tiebreakers, [13]);
    });

    test('four of a kind places quad rank before kicker', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('7', '♠'), card('7', '♥')],
        [card('7', '♦'), card('7', '♣'), card('K', '♠'), card('2', '♦'), card('5', '♣')],
      );
      expect(hand.rank, HandRank.fourOfAKind);
      expect(hand.tiebreakers, [7, 13]);
    });

    test('full house uses [trip, pair] tiebreaker order', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('8', '♠'), card('8', '♥')],
        [card('8', '♦'), card('Q', '♣'), card('Q', '♠'), card('2', '♦'), card('5', '♣')],
      );
      expect(hand.rank, HandRank.fullHouse);
      expect(hand.tiebreakers, [8, 12]);
    });

    test('flush tiebreakers are the 5 ranks descending', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('A', '♠'), card('10', '♠')],
        [card('K', '♠'), card('7', '♠'), card('3', '♠'), card('2', '♦'), card('Q', '♣')],
      );
      expect(hand.rank, HandRank.flush);
      expect(hand.tiebreakers, [14, 13, 10, 7, 3]);
    });

    test('straight, nine high', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('9', '♠'), card('8', '♥')],
        [card('7', '♦'), card('6', '♣'), card('5', '♠'), card('2', '♦'), card('K', '♣')],
      );
      expect(hand.rank, HandRank.straight);
      expect(hand.tiebreakers, [9]);
    });

    test('wheel straight A-2-3-4-5 scores as 5-high, not 14-high', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('A', '♠'), card('2', '♥')],
        [card('3', '♦'), card('4', '♣'), card('5', '♠'), card('K', '♦'), card('Q', '♣')],
      );
      expect(hand.rank, HandRank.straight);
      expect(hand.tiebreakers, [5]);
    });

    test('three of a kind', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('9', '♠'), card('9', '♥')],
        [card('9', '♦'), card('K', '♣'), card('7', '♠'), card('4', '♦'), card('2', '♣')],
      );
      expect(hand.rank, HandRank.threeOfAKind);
      expect(hand.tiebreakers, [9, 13, 7]);
    });

    test('two pair with kicker', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('A', '♠'), card('A', '♥')],
        [card('K', '♦'), card('K', '♣'), card('5', '♠'), card('7', '♦'), card('2', '♣')],
      );
      expect(hand.rank, HandRank.twoPair);
      expect(hand.tiebreakers, [14, 13, 7]);
    });

    test('one pair', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('9', '♠'), card('9', '♥')],
        [card('K', '♦'), card('Q', '♣'), card('J', '♠'), card('7', '♦'), card('2', '♣')],
      );
      expect(hand.rank, HandRank.onePair);
      expect(hand.tiebreakers, [9, 13, 12, 11]);
    });

    test('high card', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('A', '♠'), card('Q', '♥')],
        [card('K', '♦'), card('9', '♣'), card('7', '♠'), card('4', '♦'), card('2', '♣')],
      );
      expect(hand.rank, HandRank.highCard);
      expect(hand.tiebreakers, [14, 13, 12, 9, 7]);
    });

    test('best 5 of 7 picks the flush', () {
      final hand = HandEvaluator.evaluateBestHand(
        [card('A', '♥'), card('Q', '♥')],
        [card('2', '♥'), card('5', '♥'), card('9', '♥'), card('K', '♥'), card('A', '♣')],
      );
      expect(hand.rank, HandRank.flush);
      expect(hand.winningCards.length, 5);
      expect(hand.winningCards.map((c) => c.suit).toSet().length, 1);
    });

    test('determineWinners returns single winner index', () {
      final community = [card('K', '♦'), card('Q', '♣'), card('J', '♠'), card('7', '♦'), card('2', '♣')];
      final players = [
        player('a', [card('A', '♠'), card('A', '♥')]), // pair aces
        player('b', [card('3', '♦'), card('4', '♦')]), // high card
      ];
      expect(HandEvaluator.determineWinners(players, community), [0]);
    });

    test('determineWinners returns original indices for split pot', () {
      final community = [card('K', '♦'), card('Q', '♣'), card('J', '♠'), card('9', '♥'), card('2', '♣')];
      final players = [
        player('a', [card('A', '♦'), card('A', '♣')]), // pair aces
        player('b', [card('3', '♦'), card('4', '♦')]), // high card (loses)
        player('c', [card('A', '♥'), card('A', '♠')]), // pair aces (ties with a)
      ];
      expect(HandEvaluator.determineWinners(players, community), [0, 2]);
    });

    test('determineWinners excludes folded player even with royal flush', () {
      final community = [card('Q', '♠'), card('J', '♠'), card('10', '♠'), card('5', '♥'), card('3', '♦')];
      final players = [
        player('a', [card('A', '♠'), card('K', '♠')], folded: true), // folded royal flush
        player('b', [card('2', '♦'), card('2', '♣')]), // pair of 2s
      ];
      expect(HandEvaluator.determineWinners(players, community), [1]);
    });
  });
}
