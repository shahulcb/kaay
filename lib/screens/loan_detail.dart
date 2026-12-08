import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'amount.dart';
import 'loan_form.dart';

class LoanDetailScreen extends StatelessWidget {
  const LoanDetailScreen(this.id, {super.key});
  final int id;

  Future<void> _repay(BuildContext context, Loan l) async {
    final v = await AmountScreen.ask(
      context,
      title: l.lent ? 'Money received' : 'Money paid back',
      action: 'Save',
      max: l.outstanding,
    );
    if (v == null || !context.mounted) return;
    celebrate(context);
    await store.saveLoan(
      l.withRepayments([...l.repayments, Repayment(DateTime.now(), v)]),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final l = store.loan(id);
      if (l == null) return const Scaffold();
      final fmt = DateFormat('d MMM yyyy');
      final overdue = l.isOverdue(DateTime.now());

      return Scaffold(
        appBar: AppBar(
          title: Text(l.person),
          actions: [
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(LucideIcons.squarePen),
              onPressed: () => push(context, LoanFormScreen(loan: l)),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(LucideIcons.trash2),
              onPressed: () async {
                if (!await confirm(context, 'Delete this entry?', 'Delete')) {
                  return;
                }
                if (context.mounted) Navigator.pop(context);
                await store.deleteLoan(id);
              },
            ),
          ],
        ),
        body: Page(
          children: [
            Panel(
              child: Column(
                children: [
                  Avatar(l.person, radius: 30),
                  const SizedBox(height: 12),
                  Text(
                    l.isSettled
                        ? 'Settled'
                        : l.lent
                        ? '${l.person} owes you'
                        : 'You owe ${l.person}',
                  ),
                  CountMoney(l.outstanding),
                  const SizedBox(height: 12),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: l.repaid / l.amount),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('${money(l.repaid)} of ${money(l.amount)} repaid'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: Text(l.lent ? 'Lent on' : 'Borrowed on'),
                    trailing: Text(fmt.format(l.date)),
                  ),
                  if (l.dueDate != null)
                    ListTile(
                      title: Text(overdue ? 'Overdue since' : 'Return by'),
                      trailing: Text(
                        fmt.format(l.dueDate!),
                        style: TextStyle(
                          color: overdue
                              ? Theme.of(context).colorScheme.error
                              : null,
                        ),
                      ),
                    ),
                  if (l.note.isNotEmpty) ListTile(title: Text(l.note)),
                ],
              ),
            ),
            if (!l.isSettled)
              FilledButton.icon(
                icon: const Icon(LucideIcons.check),
                label: Text(
                  l.lent ? 'Record money received' : 'Record payment',
                ),
                onPressed: () => _repay(context, l),
              ),
            if (l.repayments.isNotEmpty) ...[
              const Section('Repayments'),
              for (var i = l.repayments.length - 1; i >= 0; i--)
                ListTile(
                  title: Text(money(l.repayments[i].amount)),
                  subtitle: Text(fmt.format(l.repayments[i].on)),
                  trailing: i == l.repayments.length - 1
                      ? TextButton(
                          onPressed: () => store.saveLoan(
                            l.withRepayments(l.repayments.sublist(0, i)),
                          ),
                          child: const Text('Undo'),
                        )
                      : null,
                ),
            ],
          ],
        ),
      );
    },
  );
}
