import 'package:flutter/material.dart';

import 'reminder.dart';
import 'reminder_store.dart';

/// Lists the farm task reminders, with switches to turn each on or off.
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key, required this.store});

  final ReminderStore store;

  Future<void> _openEditor(BuildContext context, [Reminder? existing]) {
    return Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReminderEditScreen(store: store, existing: existing),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Farm Reminders',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final reminders = store.reminders;
          if (reminders.isEmpty) return const _EmptyState();
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: reminders.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, i) {
              final r = reminders[i];
              return Dismissible(
                key: ValueKey(r.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  color: Colors.red,
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                onDismissed: (_) {
                  store.delete(r.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Deleted "${r.title}"')),
                  );
                },
                child: _ReminderTile(
                  reminder: r,
                  onTap: () => _openEditor(context, r),
                  onToggle: (on) => store.setEnabled(r.id, on),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.green,
        tooltip: 'Add reminder',
        onPressed: () => _openEditor(context),
        child: const Icon(Icons.add_alarm, size: 30, color: Colors.white),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.alarm, size: 64, color: Colors.black26),
            SizedBox(height: 16),
            Text(
              'No reminders yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            SizedBox(height: 8),
            Text(
              'Tap + to set an alarm for watering, harvest, feeding or orders.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    required this.reminder,
    required this.onTap,
    required this.onToggle,
  });

  final Reminder reminder;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final r = reminder;
    final faded = r.enabled ? Colors.black : Colors.black38;
    final next = r.nextRing();
    final subtitle = [
      r.repeatLabel,
      if (r.snoozedUntil != null && next != null)
        'snoozed until ${TimeOfDay.fromDateTime(next).format(context)}'
      else if (next != null)
        describeNext(next, DateTime.now()),
    ].join(' · ');

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor:
            r.enabled ? r.category.color : r.category.color.withAlpha(80),
        child: Icon(r.category.icon, color: Colors.white),
      ),
      title: Text(
        r.time.format(context),
        style: TextStyle(
            fontSize: 26, fontWeight: FontWeight.w400, color: faded),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.title,
              style: TextStyle(fontWeight: FontWeight.w600, color: faded)),
          Text(subtitle, style: const TextStyle(color: Colors.black54)),
        ],
      ),
      trailing: Switch(
        value: r.enabled,
        activeTrackColor: Colors.green,
        onChanged: onToggle,
      ),
    );
  }
}

/// "today", "tomorrow" or the weekday of [next], relative to [now].
String describeNext(DateTime next, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(next.year, next.month, next.day);
  final days = day.difference(today).inHours ~/ 24;
  if (days <= 0) return 'today';
  if (days == 1) return 'tomorrow';
  return weekdayLabels[next.weekday]!;
}

/// Creates a reminder, or edits [existing].
class ReminderEditScreen extends StatefulWidget {
  const ReminderEditScreen({super.key, required this.store, this.existing});

  final ReminderStore store;
  final Reminder? existing;

  @override
  State<ReminderEditScreen> createState() => _ReminderEditScreenState();
}

class _ReminderEditScreenState extends State<ReminderEditScreen> {
  late final TextEditingController _title =
      TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _note =
      TextEditingController(text: widget.existing?.note ?? '');
  late TimeOfDay _time = widget.existing?.time ?? _defaultTime();
  late ReminderCategory _category =
      widget.existing?.category ?? ReminderCategory.watering;
  late Set<int> _days = {...?widget.existing?.days};
  String? _titleError;

  static TimeOfDay _defaultTime() {
    final soon = DateTime.now().add(const Duration(minutes: 1));
    return TimeOfDay(hour: soon.hour, minute: soon.minute);
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  void _save() {
    final title = _title.text.trim().isEmpty
        ? _category.label
        : _title.text.trim();
    if (title.length > 60) {
      setState(() => _titleError = 'Keep the name under 60 characters');
      return;
    }
    final existing = widget.existing;
    if (existing == null) {
      widget.store.add(
        title: title,
        category: _category,
        hour: _time.hour,
        minute: _time.minute,
        days: _days,
        note: _note.text.trim(),
      );
    } else {
      widget.store.update(existing.copyWith(
        title: title,
        category: _category,
        hour: _time.hour,
        minute: _time.minute,
        days: _days,
        note: _note.text.trim(),
        enabled: true,
      ));
    }
    Navigator.of(context).pop();
  }

  void _delete() {
    widget.store.delete(widget.existing!.id);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit reminder' : 'New reminder'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: _delete,
            ),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: TextButton(
              key: const Key('pick-time'),
              onPressed: _pickTime,
              child: Text(
                _time.format(context),
                style: const TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w300,
                  color: Colors.black,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionLabel('Task'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in ReminderCategory.values)
                ChoiceChip(
                  avatar: Icon(c.icon,
                      size: 18,
                      color: _category == c ? Colors.white : c.color),
                  label: Text(c.label),
                  selected: _category == c,
                  selectedColor: c.color,
                  labelStyle: TextStyle(
                      color: _category == c ? Colors.white : Colors.black),
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            key: const Key('title-field'),
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Name',
              hintText: 'e.g. Water the tomato beds',
              errorText: _titleError,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionLabel('Repeat'),
          Wrap(
            spacing: 6,
            children: [
              for (final entry in weekdayLabels.entries)
                FilterChip(
                  label: Text(entry.value),
                  selected: _days.contains(entry.key),
                  selectedColor: Colors.green.shade100,
                  onSelected: (on) => setState(() {
                    _days = {..._days};
                    on ? _days.add(entry.key) : _days.remove(entry.key);
                  }),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _days.isEmpty
                  ? 'No days picked: rings once.'
                  : 'Repeats on the days picked.',
              style: const TextStyle(color: Colors.black54),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _note,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Note (optional)',
              hintText: 'e.g. Field B, use drip line',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  }
}
