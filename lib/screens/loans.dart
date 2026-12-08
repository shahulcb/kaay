import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'amount.dart';
import 'loan_detail.dart';
import 'loan_form.dart';
import 'person.dart';

/// Asks for the amount first, then who and when.
Future<void> newLoan(BuildContext context, bool lent, {String? person}) async {
  final amount = await AmountScreen.ask(
    context,
    title: lent ? 'I lent' : 'I borrowed',
    action: 'Next',
  );
  if (amount != null && context.mounted) {
    push(context, LoanFormScreen(lent: lent, amount: amount, person: person));
  }
}

class LoanRow extends StatelessWidget {
  const LoanRow(this.loan, {super.key});
  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final overdue = loan.isOverdue(DateTime.now());
    final fmt = DateFormat('d MMM');
    return MoneyRow(
      title: loan.person,
      subtitle: loan.isSettled
          ? 'Settled'
          : loan.dueDate == null
          ? 'Since ${fmt.format(loan.date)}'
          : '${overdue ? 'Overdue since' : 'Due'} ${fmt.format(loan.dueDate!)}',
      amount: money(loan.isSettled ? loan.amount : loan.outstanding),
      caption: loan.lent ? 'Lent' : 'Borrowed',
      alert: overdue,
      onTap: () => push(context, LoanDetailScreen(loan.id!)),
    );
  }
}

class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  /// null shows everyone.
  bool? _lent;

  @override
  Widget build(BuildContext context) {
    final all = people(store.loans);
    final receive = all.fold(0, (sum, p) => sum + p.toReceive);
    final pay = all.fold(0, (sum, p) => sum + p.toPay);
    final shown = [
      for (final p in all)
        if (_lent == null || (_lent! ? p.toReceive : p.toPay) > 0) p,
    ]..sort((a, b) => b.net.abs().compareTo(a.net.abs()));

    return Page(
      children: [
        Panel(
          child: Column(
            children: [
              Row(
                children: [
                  for (final (label, value) in [
                    ('To receive', receive),
                    ('To pay', pay),
                  ])
                    Expanded(
                      child: Column(
                        children: [Text(label), CountMoney(value, size: 26)],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  QuickAction(
                    LucideIcons.arrowUpRight,
                    'I lent',
                    () => newLoan(context, true),
                    primary: true,
                  ),
                  QuickAction(
                    LucideIcons.arrowDownLeft,
                    'I borrowed',
                    () => newLoan(context, false),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Section('People'),
        Wrap(
          spacing: 8,
          children: [
            for (final (value, label) in const [
              (null, 'All'),
              (true, 'Owe you'),
              (false, 'You owe'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _lent == value,
                onSelected: (_) => setState(() => _lent = value),
              ),
          ],
        ),
        if (shown.isEmpty) const Empty(LucideIcons.users, 'No one here yet.'),
        for (final (i, p) in shown.indexed)
          Appear(
            key: ValueKey((_lent, p.key)),
            index: i,
            child: MoneyRow(
              title: p.name,
              subtitle:
                  '${p.loans.length} ${p.loans.length == 1 ? 'entry' : 'entries'}'
                  '${p.loans.any((l) => l.isOverdue(DateTime.now())) ? ' · overdue' : ''}',
              amount: money(p.net.abs()),
              caption: p.net > 0
                  ? 'Owes you'
                  : p.net < 0
                  ? 'You owe'
                  : 'All even',
              alert: p.loans.any((l) => l.isOverdue(DateTime.now())),
              onTap: () => push(context, PersonScreen(p.name)),
            ),
          ),
      ],
    );
  }
}
