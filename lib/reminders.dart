import 'package:intl/intl.dart';

import 'models.dart';

class Reminder {
  Reminder(this.at, this.title, this.body);
  final DateTime at;
  final String title;
  final String body;
}

/// How many days an overdue EMI keeps reminding (refreshed each time the app opens).
const overdueDays = 14;

/// Android caps pending alarms per app, so only the soonest ones are kept.
const maxReminders = 200;

List<Reminder> buildReminders({
  required List<Emi> emis,
  required List<Account> accounts,
  required Set<int> daysBefore,
  required int hour,
  required int minute,
  required DateTime now,
  List<Loan> loans = const [],
}) {
  final out = <Reminder>[];
  final today = dateOnly(now);
  final fmt = DateFormat('d MMM');
  DateTime at(DateTime d, [int offset = 0]) =>
      DateTime(d.year, d.month, d.day + offset, hour, minute);
  void add(DateTime when, String title, String body) {
    if (when.isAfter(now)) out.add(Reminder(when, title, body));
  }

  final horizon = DateTime(today.year, today.month + 3, today.day);
  final perAccount = <(int, DateTime), int>{};

  for (final e in emis) {
    final dues = e.unpaidUntil(horizon);
    for (final due in dues) {
      for (final d in daysBefore) {
        final when = d == 0
            ? 'today'
            : d == 1
            ? 'tomorrow'
            : 'in $d days';
        add(
          at(due, -d),
          '${e.name} due $when',
          '${money(e.amount)} on ${fmt.format(due)}',
        );
      }
      if (e.accountId != null && !due.isBefore(today)) {
        final key = (e.accountId!, due);
        perAccount[key] = (perAccount[key] ?? 0) + e.amount;
      }
    }
    // One overdue alert a day, however many instalments are behind.
    if (dues.isNotEmpty) {
      final first = dues.first;
      final start = first.isBefore(today)
          ? today
          : DateTime(first.year, first.month, first.day + 1);
      for (var i = 0; i < overdueDays; i++) {
        add(
          at(start, i),
          '${e.name} is overdue',
          '${money(e.amount)} was due ${fmt.format(first)}. Mark it paid once done.',
        );
      }
    }
  }

  if (daysBefore.isNotEmpty) {
    final lead = daysBefore.reduce((a, b) => a > b ? a : b);
    for (final entry in perAccount.entries) {
      final (id, due) = entry.key;
      final account = accounts.where((a) => a.id == id).firstOrNull;
      if (account == null) continue;
      add(
        at(due, -lead),
        'Keep money in ${account.label}',
        'Keep ${money(entry.value)} ready by ${fmt.format(due)}',
      );
    }
  }

  for (final l in loans) {
    final due = l.dueDate;
    if (due == null || l.isSettled) continue;
    final what = l.lent
        ? 'Collect ${money(l.outstanding)} from ${l.person}'
        : 'Pay ${money(l.outstanding)} to ${l.person}';
    for (final d in daysBefore) {
      add(at(due, -d), what, 'Due on ${fmt.format(due)}');
    }
    final start = due.isBefore(today)
        ? today
        : DateTime(due.year, due.month, due.day + 1);
    for (var i = 0; i < overdueDays; i++) {
      add(at(start, i), what, 'Overdue since ${fmt.format(due)}');
    }
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(maxReminders).toList();
}
