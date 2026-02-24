import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../services/team_service.dart';
import '../../utils/helpers.dart';

void showTeamSettingsDialog({
  required BuildContext context,
  required Team team,
  required TeamService teamService,
  required VoidCallback onTeamReloaded,
}) {
  final descController = TextEditingController(text: team.description);
  int selectedEmblemIndex = team.emblemIndex;
  int selectedColorIndex = team.colorIndex;
  bool isOpenTeam = team.isOpen;

  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.8),
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) {
        final selectedColor = TeamColors.getColor(selectedColorIndex);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
              maxWidth: 400,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: selectedColor.withValues(alpha: 0.3)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        selectedColor.withValues(alpha: 0.1),
                        selectedColor.withValues(alpha: 0.02),
                      ],
                    ),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Team Settings',
                          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.close_rounded, color: Colors.white.withValues(alpha: 0.6), size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
                // Scrollable content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        // Team Color Selector (Captain only)
                        if (team.isCaptain(teamService.currentUserId ?? '')) ...[
                          Text(
                            'Team Color',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6), fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: List.generate(TeamColors.colors.length, (index) {
                              final color = TeamColors.getColor(index);
                              final isSelected = index == selectedColorIndex;
                              return GestureDetector(
                                onTap: () => setSheetState(() => selectedColorIndex = index),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: isSelected ? 48 : 44,
                                  height: isSelected ? 48 : 44,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    border: isSelected
                                        ? Border.all(color: Colors.white, width: 3)
                                        : Border.all(color: Colors.white.withValues(alpha: 0.2), width: 2),
                                    boxShadow: isSelected
                                        ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 12)]
                                        : null,
                                  ),
                                  child: isSelected
                                      ? const Center(
                                          child: Icon(Icons.check_rounded, color: Colors.white, size: 20),
                                        )
                                      : null,
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 24),
                        ],
                        // Emblem selector
                        Text(
                          'Team Emblem',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6), fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 12),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 6,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 1,
                          ),
                          itemCount: TeamEmblem.emblems.length,
                          itemBuilder: (context, index) {
                            final isSelected = index == selectedEmblemIndex;
                            final emblemColor = TeamEmblem.getEmblemColor(index);
                            return GestureDetector(
                              onTap: () => setSheetState(() => selectedEmblemIndex = index),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isSelected ? selectedColor.withValues(alpha: 0.15) : const Color(0xFF2A2A2A),
                                  borderRadius: BorderRadius.circular(10),
                                  border: isSelected ? Border.all(color: selectedColor, width: 2) : null,
                                ),
                                child: Center(
                                  child: Text(
                                    TeamEmblem.emblems[index],
                                    style: TextStyle(
                                      fontSize: 22,
                                      color: emblemColor,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        // Description
                        Text(
                          'Description',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6), fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: descController,
                          maxLines: 3,
                          maxLength: 200,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: 'Enter team description...',
                            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
                            filled: true,
                            fillColor: const Color(0xFF2A2A2A),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            counterStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Team Privacy Toggle (Captain only)
                        if (team.isCaptain(teamService.currentUserId ?? '')) ...[
                          Text(
                            'Team Privacy',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6), fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2A2A2A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isOpenTeam ? Icons.lock_open_rounded : Icons.lock_rounded,
                                  color: isOpenTeam ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.5),
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isOpenTeam ? 'Open Team' : 'Invite Only',
                                        style: const TextStyle(
                                            color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isOpenTeam ? 'Anyone can join' : 'Only invited players can join',
                                        style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => setSheetState(() => isOpenTeam = !isOpenTeam),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 48,
                                    height: 28,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: isOpenTeam ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: AnimatedAlign(
                                      duration: const Duration(milliseconds: 200),
                                      alignment: isOpenTeam ? Alignment.centerRight : Alignment.centerLeft,
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(11),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ],
                    ),
                  ),
                ),
                // Save button (fixed at bottom)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        try {
                          if (selectedColorIndex != team.colorIndex) {
                            await teamService.updateColor(team.id, selectedColorIndex);
                          }
                          if (selectedEmblemIndex != team.emblemIndex) {
                            await teamService.updateEmblem(team.id, selectedEmblemIndex);
                          }
                          if (descController.text != team.description) {
                            await teamService.updateDescription(team.id, descController.text);
                          }
                          if (isOpenTeam != team.isOpen) {
                            await teamService.updateIsOpen(team.id, isOpenTeam);
                          }
                          onTeamReloaded();
                          if (!context.mounted) return;
                          Navigator.pop(context);
                        } catch (e) {
                          if (!context.mounted) return;
                          showFeedback(context, 'Error: $e', type: FeedbackType.error);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: selectedColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
