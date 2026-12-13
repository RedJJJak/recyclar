import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reminder.dart';

/// Holds the reminders, saves them on the device and decides which are due.
class ReminderStore extends ChangeNotifier {
  ReminderStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const _prefsKey = 'farm_reminders_v1';

  /// A ring found later than this after its time (e.g. the app was closed)
  /// is skipped rather than rung late.
  static const missedGrace = Duration(minutes: 5);

  static const defaultSnooze = Duration(minutes: 10);

  final DateTime Function() _clock;
  final List<Reminder> _reminders = [];
  int _idCounter = 0;

  /// Reminders sorted by their next ring; switched-off ones last.
  List<Reminder> get reminders {
    final list = [..._reminders];
    list.sort((a, b) {
      final na = a.nextRing(), nb = b.nextRing();
      if (na == null && nb == null) return a.title.compareTo(b.title);
      if (na == null) return 1;
      if (nb == null) return -1;
      return na.compareTo(nb);
    });
    return List.unmodifiable(list);
  }

  Reminder? byId(String id) {
    for (final r in _reminders) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    _reminders.clear();
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        _reminders.addAll(
            list.map((e) => Reminder.fromJson(e as Map<String, dynamic>)));
      } catch (e) {
        debugPrint('Could not read saved reminders: $e');
      }
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _prefsKey, jsonEncode(_reminders.map((r) => r.toJson()).toList()));
  }

  void _changed() {
    notifyListeners();
    unawaited(_save());
  }

  Reminder add({
    required String title,
    required int hour,
    required int minute,
    ReminderCategory category = ReminderCategory.other,
    Set<int> days = const {},
    String note = '',
  }) {
    final now = _clock();
    final reminder = Reminder(
      id: '${now.microsecondsSinceEpoch}-${_idCounter++}',
      title: title,
      category: category,
      hour: hour,
      minute: minute,
      days: days,
      note: note,
      anchor: now,
    );
    _reminders.add(reminder);
    _changed();
    return reminder;
  }

  /// Replaces a reminder after editing. The schedule restarts from now.
  void update(Reminder edited) {
    final i = _reminders.indexWhere((r) => r.id == edited.id);
    if (i < 0) return;
    _reminders[i] = edited.copyWith(anchor: _clock(), clearSnooze: true);
    _changed();
  }

  void delete(String id) {
    _reminders.removeWhere((r) => r.id == id);
    _changed();
  }

  void setEnabled(String id, bool enabled) {
    final r = byId(id);
    if (r == null) return;
    update(r.copyWith(enabled: enabled));
  }

  /// Rings the reminder again after [duration].
  void snooze(String id, [Duration duration = defaultSnooze]) {
    final i = _reminders.indexWhere((r) => r.id == id);
    if (i < 0) return;
    _reminders[i] = _reminders[i]
        .copyWith(enabled: true, snoozedUntil: _clock().add(duration));
    _changed();
  }

  /// Returns the reminders that should ring now and moves their schedules on.
  /// One-time reminders switch themselves off after ringing.
  List<Reminder> takeDue() {
    final now = _clock();
    final due = <Reminder>[];
    var changed = false;
    for (var i = 0; i < _reminders.length; i++) {
      final r = _reminders[i];
      final next = r.nextRing();
      if (next == null || next.isAfter(now)) continue;
      final onTime = now.difference(next) <= missedGrace;
      final moved = r.copyWith(
        anchor: onTime ? next : now,
        clearSnooze: true,
        enabled: r.isRepeating,
      );
      _reminders[i] = moved;
      changed = true;
      if (onTime) due.add(r);
    }
    if (changed) _changed();
    return due;
  }
}
