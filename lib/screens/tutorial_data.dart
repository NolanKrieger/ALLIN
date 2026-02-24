// Playing card class
class TutorialCard {
  final String rank;
  final String suit;

  TutorialCard({required this.rank, required this.suit});

  String get display => '$rank$suit';

  bool get isRed => suit == '♥' || suit == '♦';

  int get rankValue {
    switch (rank) {
      case 'A':
        return 14;
      case 'K':
        return 13;
      case 'Q':
        return 12;
      case 'J':
        return 11;
      default:
        return int.tryParse(rank) ?? 0;
    }
  }
}

// Tutorial lesson structure
class TutorialLesson {
  final String title;
  final List<TutorialCard> playerCards;
  final List<TutorialCard> bot1Cards;
  final List<TutorialCard> bot2Cards;
  final List<TutorialCard> communityCards;
  final List<TutorialStep> steps;

  TutorialLesson({
    required this.title,
    required this.playerCards,
    required this.bot1Cards,
    required this.bot2Cards,
    required this.communityCards,
    required this.steps,
  });
}

class TutorialStep {
  final String phase; // 'preflop', 'flop', 'turn', 'river', 'showdown'
  final String lionMessage;
  final String? requiredAction; // 'fold', 'check', 'call', 'raise', 'allin', null (just info)
  final int? raiseAmount;
  final bool highlightCards;
  final bool highlightPot;
  final bool highlightActions;
  final String? botAction; // What bots do this step

  TutorialStep({
    required this.phase,
    required this.lionMessage,
    this.requiredAction,
    this.raiseAmount,
    this.highlightCards = false,
    this.highlightPot = false,
    this.highlightActions = false,
    this.botAction,
  });
}

final List<TutorialLesson> tutorialLessons = [
  // Lesson 1: Basic Introduction - Strong Hand
  TutorialLesson(
    title: 'Lesson 1: Your First Hand',
    playerCards: [
      TutorialCard(rank: 'A', suit: '♠'),
      TutorialCard(rank: 'A', suit: '♥'),
    ],
    bot1Cards: [
      TutorialCard(rank: 'K', suit: '♣'),
      TutorialCard(rank: 'Q', suit: '♣'),
    ],
    bot2Cards: [
      TutorialCard(rank: '7', suit: '♦'),
      TutorialCard(rank: '2', suit: '♠'),
    ],
    communityCards: [
      TutorialCard(rank: 'A', suit: '♣'),
      TutorialCard(rank: '8', suit: '♦'),
      TutorialCard(rank: '3', suit: '♠'),
      TutorialCard(rank: '5', suit: '♥'),
      TutorialCard(rank: 'J', suit: '♣'),
    ],
    steps: [
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "Welcome to Texas Hold'em! 🎉\n\nI'm Leo the Lion, and I'll teach you how to play poker!\n\nYou've been dealt two cards - these are YOUR hole cards. Only you can see them!",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "Wow! You have Pocket Aces (A♠ A♥)! 🔥\n\nThis is the BEST starting hand in poker! Two Aces give you a powerful pair before any community cards are dealt.",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "See the pot in the middle? That's 150 chips from the blinds.\n\nThe current bet is 100 (the big blind). You need to at least CALL this amount to stay in the hand.",
        highlightPot: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "With such a strong hand, let's RAISE! 💪\n\nRaising puts pressure on opponents and builds the pot when you have great cards.\n\nTap the RAISE button!",
        requiredAction: 'raise',
        raiseAmount: 300,
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "Great raise! Bot 1 calls your raise, but Bot 2 folds.\n\nWhen someone folds, they give up their cards and any chance to win this hand.",
        botAction: 'bot1_call_bot2_fold',
      ),
      TutorialStep(
        phase: 'flop',
        lionMessage:
            "Now comes THE FLOP! 🃏\n\nThree community cards are dealt face-up. Everyone can use these cards with their hole cards to make the best 5-card hand.",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'flop',
        lionMessage:
            "AMAZING! The flop has an Ace! ♣️\n\nYou now have THREE ACES (Three of a Kind)! This is an incredibly strong hand!\n\nLet's bet to build the pot. Tap CHECK first (we're first to act).",
        requiredAction: 'check',
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'flop',
        lionMessage:
            "Bot 1 bets 200 chips. Now you can CALL, RAISE, or FOLD.\n\nWith three Aces, we should definitely RAISE!\n\nTap RAISE!",
        requiredAction: 'raise',
        raiseAmount: 600,
        botAction: 'bot1_bet',
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'flop',
        lionMessage: "Bot 1 calls your raise. The pot is growing! 💰",
        botAction: 'bot1_call',
      ),
      TutorialStep(
        phase: 'turn',
        lionMessage:
            "THE TURN - the fourth community card!\n\nOne more card to come after this. Your Three Aces are still very strong!",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'turn',
        lionMessage: "Let's keep building the pot.\n\nTap BET to put pressure on your opponent!",
        requiredAction: 'raise',
        raiseAmount: 500,
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'turn',
        lionMessage: "Bot 1 calls again! They might have something, but probably can't beat your trips!",
        botAction: 'bot1_call',
      ),
      TutorialStep(
        phase: 'river',
        lionMessage:
            "THE RIVER - the final community card! 🌊\n\nThis is it! After this, we go to showdown if anyone calls.",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'river',
        lionMessage:
            "Time for a big bet! You have an incredible hand.\n\nLet's go ALL-IN and try to win their whole stack! 🚀\n\nTap ALL-IN!",
        requiredAction: 'allin',
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'river',
        lionMessage: "Bot 1 calls the all-in! Time for SHOWDOWN! 🎯",
        botAction: 'bot1_call',
      ),
      TutorialStep(
        phase: 'showdown',
        lionMessage:
            "SHOWDOWN! All cards are revealed!\n\nBot 1 had K♣ Q♣ - they made a pair of Kings.\n\nBut YOU have THREE ACES! You WIN! 🏆🎉",
        highlightCards: true,
      ),
    ],
  ),

  // Lesson 2: When to Fold
  TutorialLesson(
    title: 'Lesson 2: Knowing When to Fold',
    playerCards: [
      TutorialCard(rank: '7', suit: '♦'),
      TutorialCard(rank: '2', suit: '♣'),
    ],
    bot1Cards: [
      TutorialCard(rank: 'A', suit: '♠'),
      TutorialCard(rank: 'K', suit: '♠'),
    ],
    bot2Cards: [
      TutorialCard(rank: 'Q', suit: '♥'),
      TutorialCard(rank: 'Q', suit: '♦'),
    ],
    communityCards: [
      TutorialCard(rank: 'A', suit: '♥'),
      TutorialCard(rank: 'K', suit: '♦'),
      TutorialCard(rank: '9', suit: '♠'),
      TutorialCard(rank: '4', suit: '♣'),
      TutorialCard(rank: 'A', suit: '♣'),
    ],
    steps: [
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "Not every hand is a winner! 😅\n\nLook at your cards: 7♦ 2♣\n\nThis is called 'Seven-Deuce' - it's actually the WORST starting hand in poker!",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "Your cards don't connect (not suited, not close in rank).\n\nSmart players FOLD weak hands like this to save chips for better opportunities.\n\nTap FOLD!",
        requiredAction: 'fold',
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage: "Great decision! 👍\n\nBy folding, you saved your chips. Let's watch what happens...",
      ),
      TutorialStep(
        phase: 'showdown',
        lionMessage:
            "Bot 1 won with Two Pair (Aces and Kings)!\n\nIf you had stayed in, you would have lost a lot of chips. Folding weak hands is a KEY skill in poker! 🧠",
        highlightCards: true,
      ),
    ],
  ),

  // Lesson 3: Position and Betting
  TutorialLesson(
    title: 'Lesson 3: Reading the Board',
    playerCards: [
      TutorialCard(rank: 'K', suit: '♥'),
      TutorialCard(rank: 'Q', suit: '♥'),
    ],
    bot1Cards: [
      TutorialCard(rank: '10', suit: '♠'),
      TutorialCard(rank: '9', suit: '♠'),
    ],
    bot2Cards: [
      TutorialCard(rank: '5', suit: '♣'),
      TutorialCard(rank: '5', suit: '♦'),
    ],
    communityCards: [
      TutorialCard(rank: 'J', suit: '♥'),
      TutorialCard(rank: '10', suit: '♥'),
      TutorialCard(rank: '4', suit: '♠'),
      TutorialCard(rank: 'A', suit: '♥'),
      TutorialCard(rank: '2', suit: '♣'),
    ],
    steps: [
      TutorialStep(
        phase: 'preflop',
        lionMessage:
            "Let's learn about DRAWS! 🎨\n\nYou have K♥ Q♥ - two hearts! This is called a 'suited' hand and it's pretty good!",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage: "Suited hands can make FLUSHES (5 cards of the same suit).\n\nLet's see the flop! Tap CALL.",
        requiredAction: 'call',
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'preflop',
        lionMessage: "Both bots call. On to the flop!",
        botAction: 'both_call',
      ),
      TutorialStep(
        phase: 'flop',
        lionMessage:
            "WOW! Look at this flop! J♥ 10♥ 4♠\n\nYou have a FLUSH DRAW (4 hearts, need 1 more) AND a STRAIGHT DRAW (K-Q-J-10, need an Ace or 9)!",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'flop',
        lionMessage:
            "This is called a 'MONSTER DRAW'! 🐉\n\nYou have many cards that can help you. Let's see another card. Tap CHECK.",
        requiredAction: 'check',
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'flop',
        lionMessage: "Everyone checks. Free card!",
        botAction: 'both_check',
      ),
      TutorialStep(
        phase: 'turn',
        lionMessage:
            "THE TURN: A♥ !!! 🎉\n\nYOU HIT YOUR FLUSH! K♥ Q♥ J♥ 10♥ A♥ - that's a ROYAL FLUSH, the BEST hand possible!",
        highlightCards: true,
      ),
      TutorialStep(
        phase: 'turn',
        lionMessage:
            "When you have the NUTS (best possible hand), you want to extract maximum value!\n\nLet's bet small to keep them in. Tap BET!",
        requiredAction: 'raise',
        raiseAmount: 200,
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'turn',
        lionMessage: "Both bots call your small bet. Perfect! 😈",
        botAction: 'both_call',
      ),
      TutorialStep(
        phase: 'river',
        lionMessage:
            "The river doesn't matter - you already have the unbeatable hand!\n\nTime to get paid. Tap ALL-IN! 💰",
        requiredAction: 'allin',
        highlightActions: true,
      ),
      TutorialStep(
        phase: 'river',
        lionMessage: "Bot 1 folds but Bot 2 calls with their pocket 5s!",
        botAction: 'bot1_fold_bot2_call',
      ),
      TutorialStep(
        phase: 'showdown',
        lionMessage:
            "ROYAL FLUSH! 👑\n\nThe rarest and most powerful hand in poker! You played that perfectly - building the pot when you had a draw, then going for value when you hit!\n\nCongratulations, you've completed the tutorial! 🎓",
        highlightCards: true,
      ),
    ],
  ),
];
