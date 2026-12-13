import 'package:flutter/material.dart';

/// The kind of farm task a reminder is for. Drives the icon and colour.
enum ReminderCategory {
  watering('Watering', Icons.water_drop, Colors.blue),
  harvest('Harvest', Icons.agriculture, Colors.orange),
  feeding('Feeding', Icons.pets, Colors.brown),
  orders('Orders', Icons.local_shipping, Colors.purple),
  other('Other', Icons.task_alt, Colors.green);

  const ReminderCategory(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  static ReminderCategory fromName(String? name) => ReminderCategory.values
      .firstWhere((c) => c.name == name, orElse: () => ReminderCategory.other);
}

/// Short weekday labels indexed by [DateTime.weekday] (1 = Monday).
const weekdayLabels = {
  DateTime.monday: 'Mon',
  DateTime.tuesday: 'Tue',
  DateTime.wednesday: 'Wed',
  DateTime.thursday: 'Thu',
  DateTime.friday: 'Fri',
  DateTime.saturday: 'Sat',
  DateTime.sunday: 'Sun',
};

/// A farm task alarm: rings at [hour]:[minute] on the chosen [days], or once
/// when [days] is empty.
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.hour,
    required this.minute,
    required this.anchor,
    this.category = ReminderCategory.other,
    this.days = const {},
    this.note = '',
    this.enabled = true,
    this.snoozedUntil,
  });

  final String id;
  final String title;
  final ReminderCategory category;
  final int hour;
  final int minute;

  /// Weekdays to repeat on ([DateTime.monday]..[DateTime.sunday]).
  /// Empty means a one-time reminder.
  final Set<int> days;
  final String note;
  final bool enabled;

  /// The next ring is searched for strictly after this moment. It moves
  /// forward each time the reminder rings, is edited or is switched on.
  final DateTime anchor;

  /// When set, the reminder rings at this time instead of its schedule.
  final DateTime? snoozedUntil;

  bool get isRepeating => days.isNotEmpty;

  TimeOfDay get time => TimeOfDay(hour: hour, minute: minute);

  /// The next time this reminder should ring, or null if it is switched off.
  DateTime? nextRing() {
    if (!enabled) return null;
    if (snoozedUntil != null) return snoozedUntil;
    return nextOccurrenceAfter(anchor);
  }

  /// First scheduled time strictly after [after] that matches the schedule.
  DateTime nextOccurrenceAfter(DateTime after) {
    for (var offset = 0; offset <= 7; offset++) {
      final candidate =
          DateTime(after.year, after.month, after.day + offset, hour, minute);
      if (!candidate.isAfter(after)) continue;
      if (days.isEmpty || days.contains(candidate.weekday)) return candidate;
    }
    // Unreachable: any weekday set matches within 8 days.
    throw StateError('No occurrence found for $id');
  }

  /// Human summary of the repeat schedule, e.g. "Once", "Every day",
  /// "Weekdays", "Mon, Wed, Fri".
  String get repeatLabel {
    if (days.isEmpty) return 'Once';
    if (days.length == 7) return 'Every day';
    const weekdays = {1, 2, 3, 4, 5};
    if (days.length == 5 && days.containsAll(weekdays)) return 'Weekdays';
    if (days.length == 2 && days.containsAll({6, 7})) return 'Weekends';
    final sorted = days.toList()..sort();
    return sorted.map((d) => weekdayLabels[d]).join(', ');
  }

  Reminder copyWith({
    String? title,
    ReminderCategory? category,
    int? hour,
    int? minute,
    Set<int>? days,
    String? note,
    bool? enabled,
    DateTime? anchor,
    DateTime? snoozedUntil,
    bool clearSnooze = false,
  }) {
    return Reminder(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      days: days ?? this.days,
      note: note ?? this.note,
      enabled: enabled ?? this.enabled,
      anchor: anchor ?? this.anchor,
      snoozedUntil: clearSnooze ? null : (snoozedUntil ?? this.snoozedUntil),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.name,
        'hour': hour,
        'minute': minute,
        'days': days.toList()..sort(),
        'note': note,
        'enabled': enabled,
        'anchor': anchor.toIso8601String(),
        'snoozedUntil': snoozedUntil?.toIso8601String(),
      };

  factory Reminder.fromJson(Map<String, dynamic> json) {
    final snoozed = json['snoozedUntil'] as String?;
    return Reminder(
      id: json['id'] as String,
      title: json['title'] as String,
      category: ReminderCategory.fromName(json['category'] as String?),
      hour: json['hour'] as int,
      minute: json['minute'] as int,
      days: {...(json['days'] as List? ?? const []).cast<int>()},
      note: json['note'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? true,
      anchor: DateTime.parse(json['anchor'] as String),
      snoozedUntil: snoozed == null ? null : DateTime.parse(snoozed),
    );
  }
}
