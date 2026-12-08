import 'package:emi_reminder/models.dart';
import 'package:emi_reminder/reminders.dart';
import 'package:emi_reminder/screens/amount.dart';
import 'package:emi_reminder/updates.dart';
import 'package:flutter_test/flutter_test.dart';

Emi emi({
  int day = 5,
  int total = 12,
  int paidBefore = 0,
  DateTime? first,
  List<DateTime>? paid,
}) => Emi(
  id: 1,
  name: 'Car',
  amount: 1250000,
  dueDay: day,
  totalMonths: total,
  paidBefore: paidBefore,
  firstMonth: first ?? DateTime(2027, 1),
  accountId: 1,
  payments: paid ?? [],
);

List<Reminder> remind(Emi e, DateTime now) => buildReminders(
  emis: [e],
  accounts: [Account(id: 1, bank: 'HDFC', last4: '1234')],
  daysBefore: {3, 1, 0},
  hour: 9,
  minute: 0,
  now: now,
);

void main() {
  test('due day is clamped to short months and returns afterwards', () {
    final e = emi(day: 31);
    expect(e.trackedDue(1), DateTime(2027, 2, 28));
    expect(e.trackedDue(2), DateTime(2027, 3, 31));
  });

  test('paying advances the next due date and closes the EMI', () {
    final e = emi(total: 3, paidBefore: 1);
    expect(e.nextDue, DateTime(2027, 1, 5));
    expect(e.withPayments([DateTime(2027)]).nextDue, DateTime(2027, 2, 5));
    expect(e.withPayments([DateTime(2027), DateTime(2027)]).isClosed, isTrue);
  });

  test('reminds 3 days, 1 day and on the day, plus the account alert', () {
    final r = remind(emi(), DateTime(2027, 1, 1));
    final january = r
        .where((x) => x.at.isBefore(DateTime(2027, 1, 6)))
        .toList();
    expect(january.map((x) => x.at.day), [2, 2, 4, 5]);
    expect(january.any((x) => x.title == 'Keep money in HDFC ••1234'), isTrue);
  });

  test('overdue alerts start today when already late', () {
    final r = remind(emi(), DateTime(2027, 1, 10, 8));
    expect(r.first.title, 'Car is overdue');
    expect(r.first.at, DateTime(2027, 1, 10, 9));
  });

  test('paid instalment gets no reminders', () {
    final r = remind(emi(paid: [DateTime(2027, 1, 1)]), DateTime(2027, 1, 1));
    expect(r.every((x) => x.at.isAfter(DateTime(2027, 1, 30))), isTrue);
  });

  test('survives a database round trip', () {
    final e = Emi.fromMap(emi(paid: [DateTime(2027, 1, 4)]).toMap());
    expect(e.payments, [DateTime(2027, 1, 4)]);
    expect(money(e.amount), '₹12,500');
  });

  Loan loan({bool lent = true, List<Repayment> repaid = const []}) => Loan(
    id: 1,
    person: 'Anu',
    lent: lent,
    amount: 500000,
    date: DateTime(2027, 1, 1),
    dueDate: DateTime(2027, 1, 20),
    repayments: repaid,
  );

  test('part repayments reduce the balance and settle the loan', () {
    final part = loan(repaid: [Repayment(DateTime(2027, 1, 5), 200000)]);
    expect(part.outstanding, 300000);
    expect(part.isOverdue(DateTime(2027, 1, 21)), isTrue);
    final full = loan(repaid: [Repayment(DateTime(2027, 1, 5), 500000)]);
    expect(full.isSettled, isTrue);
    expect(Loan.fromMap(part.toMap()).outstanding, 300000);
  });

  test('loan reminders stop once settled', () {
    List<Reminder> r(Loan l) => buildReminders(
      emis: [],
      accounts: [],
      loans: [l],
      daysBefore: {1},
      hour: 9,
      minute: 0,
      now: DateTime(2027, 1, 10),
    );
    expect(r(loan()).first.title, 'Collect ₹5,000 from Anu');
    expect(r(loan(lent: false)).first.title, 'Pay ₹5,000 to Anu');
    expect(r(loan(repaid: [Repayment(DateTime(2027), 500000)])), isEmpty);
  });

  test('history shows which way the money went, newest first', () {
    final h = history([], [
      loan(repaid: [Repayment(DateTime(2027, 1, 5), 100000)]),
    ]);
    expect(h.map((e) => (e.kind, e.incoming)), [
      (EntryKind.repayment, true),
      (EntryKind.lent, false),
    ]);
  });

  test('keypad allows one point and two decimals', () {
    var text = '';
    for (final k in '0 1 2 . . 3 4 5'.split(' ')) {
      text = typeAmount(text, k);
    }
    expect(text, '12.34');
    expect(showAmount('123456.5'), '₹1,23,456.5');
  });

  test('one person is grouped across spellings, with a net balance', () {
    Loan l(String name, bool lent, int amount) =>
        Loan(person: name, lent: lent, amount: amount, date: DateTime(2027));
    final all = people([
      l('Anu Raj', true, 500000),
      l('  anu  raj ', false, 200000),
      l('Ravi', false, 100000),
    ]);
    expect(all.map((p) => p.name), ['Anu Raj', 'Ravi']);
    expect(all.first.net, 300000);
    expect(all.last.net, -100000);
  });

  test('offers only newer releases with an APK from this repository', () {
    expect(isNewer('v1.10.0', '1.9.0'), isTrue);
    expect(isNewer('v1.1.0', '1.1.0'), isFalse);
    Map<String, dynamic> release(String url) => {
      'tag_name': 'v1.2.0',
      'body': 'New',
      'assets': [
        {'browser_download_url': url, 'size': 10},
      ],
    };
    const ours =
        'https://github.com/shahulcb/kaay/releases/download/v1.2.0/Kaay.apk';
    expect(parseRelease(release(ours), '1.1.0')?.version, '1.2.0');
    expect(parseRelease(release(ours), '1.2.0'), isNull);
    expect(parseRelease(release('https://example.com/x.apk'), '1.0.0'), isNull);
  });
}
