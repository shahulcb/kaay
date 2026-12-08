import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'emi_form.dart';

class EmiDetailScreen extends StatelessWidget {
  const EmiDetailScreen(this.id, {super.key});
  final int id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final e = store.emi(id);
      if (e == null) return const Scaffold();
      final theme = Theme.of(context);
      final fmt = DateFormat('d MMM yyyy');
      final account = store.account(e.accountId);
      Widget row(String k, String v) =>
          ListTile(dense: true, title: Text(k), trailing: Text(v));

      return Scaffold(
        appBar: AppBar(
          title: Text(e.name),
          actions: [
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(LucideIcons.squarePen),
              onPressed: () => push(context, EmiFormScreen(emi: e)),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(LucideIcons.trash2),
              onPressed: () async {
                if (!await confirm(context, 'Delete ${e.name}?', 'Delete'))
                  return;
                if (context.mounted) Navigator.pop(context);
                await store.deleteEmi(id);
              },
            ),
          ],
        ),
        body: Page(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      money(e.amount),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      e.nextDue == null
                          ? 'All instalments paid'
                          : '${e.isOverdue(DateTime.now()) ? 'Overdue since' : 'Next due'} '
                                '${fmt.format(e.nextDue!)}',
                      style: TextStyle(
                        color: e.isOverdue(DateTime.now())
                            ? theme.colorScheme.error
                            : null,
                      ),
                    ),
                    const SizedBox(height: 20),
                    LinearProgressIndicator(
                      value: e.paid / e.totalMonths,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 8),
                    Text('${e.paid} of ${e.totalMonths} paid'),
                  ],
                ),
              ),
            ),
            Card(
              child: Column(
                children: [
                  row('Remaining', money(e.amount * e.remaining)),
                  if (e.lender.isNotEmpty) row('Lender', e.lender),
                  row('Debited from', account?.label ?? 'Not set'),
                ],
              ),
            ),
            if (!e.isClosed)
              FilledButton.icon(
                icon: const Icon(LucideIcons.check),
                label: Text(
                  'Mark ${DateFormat('MMMM').format(e.nextDue!)} as paid',
                ),
                onPressed: () {
                  celebrate(context);
                  store.markPaid(e);
                },
              ),
            if (e.payments.isNotEmpty) ...[
              const Section('Payment history'),
              Card(
                child: Column(
                  children: [
                    for (var i = e.payments.length - 1; i >= 0; i--)
                      ListTile(
                        title: Text(
                          DateFormat('MMMM yyyy').format(e.trackedDue(i)),
                        ),
                        subtitle: Text('Paid on ${fmt.format(e.payments[i])}'),
                        trailing: i == e.payments.length - 1
                            ? TextButton(
                                onPressed: () => store.undoPaid(e),
                                child: const Text('Undo'),
                              )
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
