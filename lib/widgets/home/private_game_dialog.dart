import 'package:flutter/material.dart';

import '../../services/room_service.dart';
import '../../utils/helpers.dart';
import '../common/animated_buttons.dart';

void showPrivateGameDialog(
  BuildContext context, {
  required void Function(String roomId, String roomPin, bool isHost) onNavigateToWaitingScreen,
}) {
  final pinController = TextEditingController();
  bool isCreating = false;
  bool isJoining = false;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxWidth: 400,
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, setModalState) => Container(
        margin: EdgeInsets.only(bottom: MediaQuery.of(context).size.height * 0.1),
        padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 16),
        decoration: const BoxDecoration(
          color: Color(0xFF141414),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),

              // Title
              const Text(
                'Private Games',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              // Create Room Button
              AnimatedTapButton(
                onTap: isCreating
                    ? null
                    : () async {
                        setModalState(() => isCreating = true);
                        try {
                          final result = await RoomService().createPrivateRoom();
                          if (!context.mounted) return;
                          Navigator.pop(context);
                          onNavigateToWaitingScreen(result['roomId']!, result['roomPin']!, true);
                        } catch (e) {
                          setModalState(() => isCreating = false);
                          if (!context.mounted) return;
                          showFeedback(context, 'Error: $e', type: FeedbackType.error);
                        }
                      },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF7C3AED)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: isCreating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text(
                            'Create Room',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Divider
              Row(
                children: [
                  Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.1))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('or', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12)),
                  ),
                  Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.1))),
                ],
              ),

              const SizedBox(height: 10),

              // PIN Input - 4 separate boxes
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  return Container(
                    width: 44,
                    height: 46,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: pinController.text.length > index
                            ? const Color(0xFF8B5CF6)
                            : Colors.white.withValues(alpha: 0.15),
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        pinController.text.length > index ? pinController.text[index] : '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),

              // Hidden TextField for input
              SizedBox(
                height: 0,
                child: TextField(
                  controller: pinController,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  autofocus: false,
                  onChanged: (_) => setModalState(() {}),
                  decoration: const InputDecoration(counterText: ''),
                ),
              ),

              // Number pad
              Column(
                children: [
                  for (var row in [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                    ['', '0', '\u232B']
                  ])
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: row.map((digit) {
                        if (digit.isEmpty) {
                          return const SizedBox(width: 56, height: 38);
                        }
                        return GestureDetector(
                          onTap: () {
                            if (digit == '\u232B') {
                              if (pinController.text.isNotEmpty) {
                                pinController.text = pinController.text.substring(0, pinController.text.length - 1);
                                setModalState(() {});
                              }
                            } else if (pinController.text.length < 4) {
                              pinController.text += digit;
                              setModalState(() {});
                            }
                          },
                          child: Container(
                            width: 56,
                            height: 38,
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF252525),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: digit == '\u232B'
                                  ? const Icon(Icons.backspace_outlined, color: Colors.white70, size: 18)
                                  : Text(
                                      digit,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),

              const SizedBox(height: 8),

              // Join Button
              AnimatedTapButton(
                onTap: isJoining
                    ? null
                    : () async {
                        final pin = pinController.text.trim();
                        if (pin.length != 4) {
                          showFeedback(context, 'Please enter a 4-digit PIN', type: FeedbackType.warning);
                          return;
                        }
                        setModalState(() => isJoining = true);
                        try {
                          final roomId = await RoomService().joinPrivateRoom(pin);
                          if (!context.mounted) return;
                          Navigator.pop(context);
                          onNavigateToWaitingScreen(roomId, pin, false);
                        } catch (e) {
                          setModalState(() => isJoining = false);
                          if (!context.mounted) return;
                          showFeedback(context, '$e', type: FeedbackType.error);
                        }
                      },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    gradient: pinController.text.length == 4
                        ? const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF7C3AED)])
                        : null,
                    color: pinController.text.length == 4 ? null : const Color(0xFF252525),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: isJoining
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            'Join Room',
                            style: TextStyle(
                              color: pinController.text.length == 4 ? Colors.white : Colors.white54,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    ),
  );
}
