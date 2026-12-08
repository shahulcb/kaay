import 'package:flutter/material.dart' hide Page;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'loans.dart';

/// Everything lent to and borrowed from one person.
class PersonScreen extends StatelessWidget {
  const PersonScreen(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final person = people(store.loans)
          .where((p) => p.key == personKey(name))
          .firstOrNull;
      final net = person?.net ?? 0;
      final shown = person?.name ?? name;
      final open = [...?person?.loans.where((l) => !l.isSettled)];
      final settled = [...?person?.loans.where((l) => l.isSettled)];

      return Scaffold(
        appBar: AppBar(title: Text(shown)),
        body: Page(
          children: [
            Panel(
              child: Column(
                children: [
                  Avatar(shown, radius: 32),
                  const SizedBox(height: 12),
                  Text(
                    net > 0
                        ? '$shown owes you'
                        : net < 0
                        ? 'You owe $shown'
                        : 'All even',
                  ),
                  CountMoney(net.abs()),
                  if ((person?.toReceive ?? 0) > 0 && (person?.toPay ?? 0) > 0)
                    Text(
                      '${money(person!.toReceive)} to receive · '
                      '${money(person.toPay)} to pay',
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      QuickAction(
                        LucideIcons.arrowUpRight,
                        'Lend',
                        () => newLoan(context, true, person: shown),
                        primary: true,
                      ),
                      QuickAction(
                        LucideIcons.arrowDownLeft,
                        'Borrow',
                        () => newLoan(context, false, person: shown),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (open.isNotEmpty) const Section('Open'),
            for (final (i, l) in open.indexed)
              Appear(key: ValueKey(l.id), index: i, child: LoanRow(l)),
            if (settled.isNotEmpty) const Section('Settled'),
            for (final (i, l) in settled.indexed)
              Appear(key: ValueKey(l.id), index: i, child: LoanRow(l)),
          ],
        ),
      );
    },
  );
}
