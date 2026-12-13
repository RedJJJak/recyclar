import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'reminder.dart';
import 'reminder_store.dart';

enum RingAction { dismiss, snooze }

/// Full-screen alarm shown when a reminder comes due. Beeps and vibrates
/// until the user snoozes or dismisses it.
class RingingScreen extends StatefulWidget {
  const RingingScreen({super.key, required this.reminder});

  final Reminder reminder;

  @override
  State<RingingScreen> createState() => _RingingScreenState();
}

class _RingingScreenState extends State<RingingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);
  Timer? _beeper;

  @override
  void initState() {
    super.initState();
    _ring();
    _beeper = Timer.periodic(const Duration(seconds: 2), (_) => _ring());
  }

  void _ring() {
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.vibrate();
  }

  @override
  void dispose() {
    _beeper?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _finish(RingAction action) => Navigator.of(context).pop(action);

  @override
  Widget build(BuildContext context) {
    final r = widget.reminder;
    final color = r.category.color;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                ScaleTransition(
                  scale: Tween(begin: 0.9, end: 1.1).animate(_pulse),
                  child: CircleAvatar(
                    radius: 56,
                    backgroundColor: color,
                    child: Icon(r.category.icon, size: 56, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  r.time.format(context),
                  style: const TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w300,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  r.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                if (r.note.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    r.note,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                ],
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: const Icon(Icons.snooze),
                    label: Text(
                        'Snooze ${ReminderStore.defaultSnooze.inMinutes} min'),
                    onPressed: () => _finish(RingAction.snooze),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: const Icon(Icons.check),
                    label: const Text('Done'),
                    onPressed: () => _finish(RingAction.dismiss),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
