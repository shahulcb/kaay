import 'dart:convert';

import 'package:intl/intl.dart';

final _money = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);
final _round = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

/// Amounts are stored in paise to avoid rounding errors.
String money(int paise) =>
    (paise % 100 == 0 ? _round : _money).format(paise / 100);

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// [day] in the given month, clamped to the month's last day (31 -> 28 Feb).
DateTime dayInMonth(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > last ? last : day);
}

class Account {
  Account({
    this.id,
    required this.bank,
    this.nickname = '',
    this.last4 = '',
    this.balance,
  });

  final int? id;
  final String bank;
  final String nickname;
  final String last4;
  final int? balance;

  String get label => last4.isEmpty ? bank : '$bank ••$last4';

  Map<String, Object?> toMap() => {
    'id': id,
    'bank': bank,
    'nickname': nickname,
    'last4': last4,
    'balance': balance,
  };

  factory Account.fromMap(Map<String, Object?> m) => Account(
    id: m['id'] as int?,
    bank: m['bank'] as String,
    nickname: m['nickname'] as String,
    last4: m['last4'] as String,
    balance: m['balance'] as int?,
  );
}

class Emi {
  Emi({
    this.id,
    required this.name,
    this.lender = '',
    required this.amount,
    required this.dueDay,
    required this.totalMonths,
    required this.paidBefore,
    required this.firstMonth,
    this.accountId,
    this.payments = const [],
  });

  final int? id;
  final String name;
  final String lender;
  final int amount;
  final int dueDay;
  final int totalMonths;

  /// Instalments already paid when the EMI was added.
  final int paidBefore;

  /// Month of the first instalment tracked in the app (day is ignored).
  final DateTime firstMonth;
  final int? accountId;

  /// Paid-on dates of the instalments marked in the app, oldest first.
  final List<DateTime> payments;

  int get paid => paidBefore + payments.length;
  int get remaining => totalMonths - paid;
  bool get isClosed => remaining <= 0;

  /// Due date of the [i]th tracked instalment (0-based).
  DateTime trackedDue(int i) =>
      dayInMonth(firstMonth.year, firstMonth.month + i, dueDay);

  DateTime? get nextDue => isClosed ? null : trackedDue(payments.length);

  /// Unpaid due dates up to and including [end].
  List<DateTime> unpaidUntil(DateTime end) => [
    for (var k = 0; k < remaining; k++)
      if (!trackedDue(payments.length + k).isAfter(end))
        trackedDue(payments.length + k),
  ];

  bool isOverdue(DateTime now) => nextDue?.isBefore(dateOnly(now)) ?? false;

  Emi withPayments(List<DateTime> p) => Emi(
    id: id,
    name: name,
    lender: lender,
    amount: amount,
    dueDay: dueDay,
    totalMonths: totalMonths,
    paidBefore: paidBefore,
    firstMonth: firstMonth,
    accountId: accountId,
    payments: p,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'lender': lender,
    'amount': amount,
    'dueDay': dueDay,
    'totalMonths': totalMonths,
    'paidBefore': paidBefore,
    'firstMonth': firstMonth.toIso8601String(),
    'accountId': accountId,
    'payments': jsonEncode([for (final d in payments) d.toIso8601String()]),
  };

  factory Emi.fromMap(Map<String, Object?> m) => Emi(
    id: m['id'] as int?,
    name: m['name'] as String,
    lender: m['lender'] as String,
    amount: m['amount'] as int,
    dueDay: m['dueDay'] as int,
    totalMonths: m['totalMonths'] as int,
    paidBefore: m['paidBefore'] as int,
    firstMonth: DateTime.parse(m['firstMonth'] as String),
    accountId: m['accountId'] as int?,
    payments: [
      for (final s in jsonDecode(m['payments'] as String) as List)
        DateTime.parse(s as String),
    ],
  );
}

class Repayment {
  const Repayment(this.on, this.amount);
  final DateTime on;
  final int amount;
}

/// Money lent to someone, or borrowed from them.
class Loan {
  Loan({
    this.id,
    required this.person,
    required this.lent,
    required this.amount,
    required this.date,
    this.dueDate,
    this.note = '',
    this.repayments = const [],
  });

  final int? id;
  final String person;

  /// True if you gave the money, false if you took it.
  final bool lent;
  final int amount;
  final DateTime date;
  final DateTime? dueDate;
  final String note;
  final List<Repayment> repayments;

  int get repaid => repayments.fold(0, (sum, r) => sum + r.amount);
  int get outstanding => amount - repaid;
  bool get isSettled => outstanding <= 0;

  bool isOverdue(DateTime now) =>
      !isSettled && (dueDate?.isBefore(dateOnly(now)) ?? false);

  Loan withRepayments(List<Repayment> r) => Loan(
    id: id,
    person: person,
    lent: lent,
    amount: amount,
    date: date,
    dueDate: dueDate,
    note: note,
    repayments: r,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'person': person,
    'lent': lent ? 1 : 0,
    'amount': amount,
    'date': date.toIso8601String(),
    'dueDate': dueDate?.toIso8601String(),
    'note': note,
    'repayments': jsonEncode([
      for (final r in repayments) [r.on.toIso8601String(), r.amount],
    ]),
  };

  factory Loan.fromMap(Map<String, Object?> m) => Loan(
    id: m['id'] as int?,
    person: m['person'] as String,
    lent: m['lent'] == 1,
    amount: m['amount'] as int,
    date: DateTime.parse(m['date'] as String),
    dueDate: m['dueDate'] == null
        ? null
        : DateTime.parse(m['dueDate'] as String),
    note: m['note'] as String,
    repayments: [
      for (final r in jsonDecode(m['repayments'] as String) as List)
        Repayment(DateTime.parse(r[0] as String), r[1] as int),
    ],
  );
}

enum EntryKind { emi, lent, borrowed, repayment }

/// One line of the money history.
class Entry {
  const Entry({
    required this.title,
    required this.on,
    required this.amount,
    required this.incoming,
    required this.kind,
    this.emiId,
    this.loanId,
  });
  final String title;
  final DateTime on;
  final int amount;
  final bool incoming;
  final EntryKind kind;
  final int? emiId;
  final int? loanId;
}

/// Everything that has moved money, newest first.
List<Entry> history(List<Emi> emis, List<Loan> loans) => [
  for (final e in emis)
    for (final on in e.payments)
      Entry(
        title: e.name,
        on: on,
        amount: e.amount,
        incoming: false,
        kind: EntryKind.emi,
        emiId: e.id,
      ),
  for (final l in loans) ...[
    Entry(
      title: l.person,
      on: l.date,
      amount: l.amount,
      incoming: !l.lent,
      kind: l.lent ? EntryKind.lent : EntryKind.borrowed,
      loanId: l.id,
    ),
    for (final r in l.repayments)
      Entry(
        title: l.person,
        on: r.on,
        amount: r.amount,
        incoming: l.lent,
        kind: EntryKind.repayment,
        loanId: l.id,
      ),
  ],
]..sort((a, b) => b.on.compareTo(a.on));

/// Names that differ only in case or spacing are the same person.
String personKey(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

class Person {
  Person(this.key, this.name);
  final String key;
  final String name;
  final List<Loan> loans = [];

  int _open(bool lent) => loans
      .where((l) => l.lent == lent && !l.isSettled)
      .fold(0, (sum, l) => sum + l.outstanding);

  int get toReceive => _open(true);
  int get toPay => _open(false);

  /// Positive when they owe you.
  int get net => toReceive - toPay;
}

/// Loans grouped by person, in the order given (newest loan first).
List<Person> people(List<Loan> loans) {
  final map = <String, Person>{};
  for (final l in loans) {
    final key = personKey(l.person);
    map.putIfAbsent(key, () => Person(key, l.person)).loans.add(l);
  }
  return map.values.toList();
}
