import 'package:flutter/material.dart';
import '../../services/user_preferences.dart';
import '../../services/haptic_service.dart';

class SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool hasToggle;
  final bool isDestructive;

  const SettingsItem({required this.icon, required this.title, this.hasToggle = false, this.isDestructive = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: isDestructive ? const Color(0xFFFF4444) : Colors.white.withValues(alpha: 0.7), size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: isDestructive ? const Color(0xFFFF4444) : Colors.white, fontSize: 16),
            ),
          ),
          if (hasToggle)
            Switch(value: true, onChanged: (v) {}, activeTrackColor: const Color(0xFF4CAF50))
          else
            Icon(Icons.chevron_right, color: Colors.white.withValues(alpha: 0.3), size: 20),
        ],
      ),
    );
  }
}

/// A working vibration toggle that reads/writes UserPreferences.
class VibrationToggleItem extends StatefulWidget {
  const VibrationToggleItem({super.key});

  @override
  State<VibrationToggleItem> createState() => _VibrationToggleItemState();
}

class _VibrationToggleItemState extends State<VibrationToggleItem> {
  late bool _enabled;

  @override
  void initState() {
    super.initState();
    _enabled = UserPreferences.vibrationEnabled;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(Icons.vibration, color: Colors.white.withValues(alpha: 0.7), size: 22),
          const SizedBox(width: 14),
          const Expanded(
            child: Text('Vibration', style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
          Switch(
            value: _enabled,
            onChanged: (value) async {
              await UserPreferences.setVibrationEnabled(value);
              setState(() => _enabled = value);
              if (value) HapticService.light();
            },
            activeTrackColor: const Color(0xFF4CAF50),
          ),
        ],
      ),
    );
  }
}
