import 'package:flutter/material.dart';
import '../utils/helpers.dart';
import '../widgets/common/animated_buttons.dart';
import '../widgets/common/mobile_wrapper.dart';
import 'tutorial_data.dart';
import 'tutorial_widgets.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> with TickerProviderStateMixin {
  int _currentLessonIndex = 0;
  int _currentStepIndex = 0;
  bool _showLionBubble = true;
  bool _waitingForAction = false;
  bool _lessonComplete = false;

  // Game state
  // ignore: unused_field
  String _gamePhase = 'preflop';
  int _pot = 150; // Starting with blinds posted
  int _playerChips = 10000;
  int _bot1Chips = 10000;
  int _bot2Chips = 10000;
  int _currentBet = 100;
  int _playerBet = 0;
  List<TutorialCard> _visibleCommunityCards = [];

  String _bot1Action = '';
  String _bot2Action = '';
  bool _showPlayerCards = true;
  bool _showBot1Cards = false;
  bool _showBot2Cards = false;

  late AnimationController _bubbleController;
  late Animation<double> _bubbleAnimation;

  final List<TutorialLesson> _lessons = tutorialLessons;

  TutorialLesson get _currentLesson => _lessons[_currentLessonIndex];
  TutorialStep get _currentStep => _currentLesson.steps[_currentStepIndex];

  @override
  void initState() {
    super.initState();
    _bubbleController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _bubbleAnimation = CurvedAnimation(
      parent: _bubbleController,
      curve: Curves.easeOutBack,
    );
    _bubbleController.forward();
    _initializeLesson();
  }

  @override
  void dispose() {
    _bubbleController.dispose();
    super.dispose();
  }

  void _initializeLesson() {
    setState(() {
      _currentStepIndex = 0;
      _gamePhase = 'preflop';
      _pot = 150;
      _playerChips = 10000;
      _bot1Chips = 10000;
      _bot2Chips = 10000;
      _currentBet = 100;
      _playerBet = 0;
      _visibleCommunityCards = [];
      _bot1Action = '';
      _bot2Action = '';
      _showPlayerCards = true;
      _showBot1Cards = false;
      _showBot2Cards = false;
      _waitingForAction = false;
      _lessonComplete = false;
      _showLionBubble = true;
    });
    _processCurrentStep();
  }

  void _processCurrentStep() {
    final step = _currentStep;

    setState(() {
      _gamePhase = step.phase;

      // Show community cards based on phase
      if (step.phase == 'flop' && _visibleCommunityCards.length < 3) {
        _visibleCommunityCards = _currentLesson.communityCards.take(3).toList();
      } else if (step.phase == 'turn' && _visibleCommunityCards.length < 4) {
        _visibleCommunityCards = _currentLesson.communityCards.take(4).toList();
      } else if (step.phase == 'river' && _visibleCommunityCards.length < 5) {
        _visibleCommunityCards = _currentLesson.communityCards.take(5).toList();
      } else if (step.phase == 'showdown') {
        _visibleCommunityCards = _currentLesson.communityCards;
        _showBot1Cards = true;
        _showBot2Cards = true;
      }

      // Process bot actions
      if (step.botAction != null) {
        _processBotAction(step.botAction!);
      }

      // Check if action is required
      _waitingForAction = step.requiredAction != null;
    });

    // Animate lion bubble
    _bubbleController.reset();
    _bubbleController.forward();
  }

  void _processBotAction(String action) {
    switch (action) {
      case 'bot1_call_bot2_fold':
        _bot1Action = 'CALL';
        _bot2Action = 'FOLD';
        _bot1Chips -= 300;
        _pot += 300;
        break;
      case 'bot1_bet':
        _bot1Action = 'BET 200';
        _bot1Chips -= 200;
        _pot += 200;
        _currentBet = 200;
        break;
      case 'bot1_call':
        _bot1Action = 'CALL';
        break;
      case 'both_call':
        _bot1Action = 'CALL';
        _bot2Action = 'CALL';
        _bot1Chips -= 100;
        _bot2Chips -= 100;
        _pot += 200;
        break;
      case 'both_check':
        _bot1Action = 'CHECK';
        _bot2Action = 'CHECK';
        break;
      case 'bot1_fold_bot2_call':
        _bot1Action = 'FOLD';
        _bot2Action = 'CALL';
        break;
    }
  }

  void _handlePlayerAction(String action) {
    if (!_waitingForAction) return;

    final step = _currentStep;
    if (step.requiredAction != action) {
      showFeedback(context, 'Try tapping ${step.requiredAction?.toUpperCase() ?? 'the correct button'}!', type: FeedbackType.warning);
      return;
    }

    setState(() {
      _waitingForAction = false;

      switch (action) {
        case 'fold':
          break;
        case 'check':
          break;
        case 'call':
          final callAmount = _currentBet - _playerBet;
          _playerChips -= callAmount;
          _playerBet = _currentBet;
          _pot += callAmount;
          break;
        case 'raise':
          final raiseAmount = step.raiseAmount ?? 300;
          _playerChips -= raiseAmount;
          _playerBet += raiseAmount;
          _pot += raiseAmount;
          _currentBet = _playerBet;
          break;
        case 'allin':
          _pot += _playerChips;
          _playerChips = 0;
          break;
      }
    });

    _nextStep();
  }

  void _nextStep() {
    if (_currentStepIndex < _currentLesson.steps.length - 1) {
      setState(() {
        _currentStepIndex++;
      });
      _processCurrentStep();
    } else {
      setState(() {
        _lessonComplete = true;
      });
    }
  }

  void _nextLesson() {
    if (_currentLessonIndex < _lessons.length - 1) {
      setState(() {
        _currentLessonIndex++;
      });
      _initializeLesson();
    } else {
      _showTutorialComplete();
    }
  }

  void _showTutorialComplete() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: const Color(0xFF00D46A).withValues(alpha: 0.5)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎓', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            const Text(
              'Tutorial Complete!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'You\'ve learned the basics of Texas Hold\'em!\n\nNow go practice in Quick Play!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00D46A),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Back to Home', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MobileWrapper(
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(),
              if (_showLionBubble)
                TutorialLionGuide(
                  currentStep: _currentStep,
                  waitingForAction: _waitingForAction,
                  lessonComplete: _lessonComplete,
                  bubbleAnimation: _bubbleAnimation,
                  onTap: _nextStep,
                ),
              TutorialBotRow(
                bot1Chips: _bot1Chips,
                bot2Chips: _bot2Chips,
                bot1Action: _bot1Action,
                bot2Action: _bot2Action,
                bot1Cards: _showBot1Cards ? _currentLesson.bot1Cards : null,
                bot2Cards: _showBot2Cards ? _currentLesson.bot2Cards : null,
                dealerBot: 1, // Bot 1 is dealer in tutorial
              ),
              const Spacer(flex: 2),
              TutorialCommunityCards(
                visibleCards: _visibleCommunityCards,
                highlightCards: _currentStep.highlightCards,
                pot: _pot,
              ),
              const Spacer(flex: 3),
              TutorialPlayerArea(
                currentLesson: _currentLesson,
                currentStep: _currentStep,
                showPlayerCards: _showPlayerCards,
                lessonComplete: _lessonComplete,
                playerChips: _playerChips,
                currentBet: _currentBet,
                playerBet: _playerBet,
                onNextStep: _nextStep,
                onNextLesson: _nextLesson,
                onReplayLesson: _initializeLesson,
                onPlayerAction: _handlePlayerAction,
                isLastLesson: _currentLessonIndex >= _lessons.length - 1,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          AnimatedPressButton(
            onTap: () => Navigator.pop(context),
            child: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          // Green AI indicator (matches game top bar)
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.school, color: Color(0xFF22C55E), size: 14),
          ),
          const SizedBox(width: 10),
          // Lesson title + progress bar
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _currentLesson.title,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: List.generate(_lessons.length, (index) {
                  return Container(
                    width: 20,
                    height: 3,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: index <= _currentLessonIndex
                          ? const Color(0xFF00D46A)
                          : Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
            ],
          ),
          const Spacer(),
          // Step counter
          Text(
            '${_currentStepIndex + 1}/${_currentLesson.steps.length}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
