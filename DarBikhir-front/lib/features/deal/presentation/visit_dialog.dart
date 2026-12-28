import 'package:flutter/material.dart';

const pastVisitMessage = 'Choisissez une heure à venir.';

/// Returns null when the member cancels. The hour may already be past: the caller explains it.
Future<DateTime?> askForVisitDate(BuildContext context) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    helpText: 'Date de la visite',
    initialDate: now.add(const Duration(days: 1)),
    firstDate: now,
    lastDate: now.add(const Duration(days: 364)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    helpText: 'Heure de la visite',
    initialTime: const TimeOfDay(hour: 10, minute: 0),
  );
  return time == null
      ? null
      : DateTime(date.year, date.month, date.day, time.hour, time.minute);
}
