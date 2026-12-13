import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';

import 'reminder.dart';
import 'reminder_store.dart';
import 'ringing_screen.dart';

/// Checks the store on a timer while the app is open and shows the ringing
/// screen for each reminder that comes due, one at a time.
class AlarmScheduler with WidgetsBindingObserver {
  AlarmScheduler({
    required this.store,
    required this.navigatorKey,
    this.interval = const Duration(seconds: 5),
  });

  final ReminderStore store;
  final GlobalKey<NavigatorState> navigatorKey;
  final Duration interval;

  Timer? _timer;
  final Queue<Reminder> _queue = Queue();
  bool _showing = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _timer ??= Timer.periodic(interval, (_) => check());
    check();
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  void check() {
    _queue.addAll(store.takeDue());
    _showNext();
  }

  Future<void> _showNext() async {
    if (_showing || _queue.isEmpty) return;
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    _showing = true;
    final reminder = _queue.removeFirst();
    final action = await navigator.push<RingAction>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => RingingScreen(reminder: reminder),
      ),
    );
    if (action == RingAction.snooze) store.snooze(reminder.id);
    _showing = false;
    _showNext();
  }
}
