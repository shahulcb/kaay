import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'accounts.dart';
import 'emi_detail.dart';
import 'emi_form.dart';
import 'history.dart';
import 'loans.dart';
import 'settings.dart';
import 'vehicles.dart';

String greeting(int hour) => hour < 12
    ? 'Good morning'
    : hour < 17
    ? 'Good afternoon'
    : 'Good evening';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.goTo});

  /// Switches the bottom tab.
  final void Function(int tab) goTo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final due = store.emis.fold(
      0,
      (sum, e) => sum + e.amount * e.unpaidUntil(monthEnd).length,
    );
    int owed(bool lent) => store.loans
        .where((l) => l.lent == lent && !l.isSettled)
        .fold(0, (sum, l) => sum + l.outstanding);
    final late =
        store.emis.where((e) => e.isOverdue(now)).length +
        store.loans.where((l) => l.isOverdue(now)).length +
        dueServices(now).length;
    // Already sorted soonest first, so overdue ones lead.
    final active = store.emis.where((e) => !e.isClosed).toList();
    final done = store.emis.where((e) => e.isClosed).toList();
    final recent = history(store.emis, store.loans).take(4).toList();

    return Page(
      children: [
        Panel(
          child: Column(
            children: [
              Row(
                children: [
                  CircleButton(
                    LucideIcons.slidersHorizontal,
                    'Settings',
                    () => push(context, const SettingsScreen()),
                  ),
                  const Expanded(
                    child: Text(
                      'കായ്',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  CircleButton(
                    LucideIcons.bell,
                    late == 0 ? 'Nothing overdue' : '$late overdue',
                    () => showOverdue(context),
                    badge: late,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(greeting(now.hour), style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 12),
              Text(
                'EMIs due by ${DateFormat('d MMM').format(monthEnd)}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              CountMoney(due),
              const SizedBox(height: 20),
              Row(
                children: [
                  QuickAction(
                    LucideIcons.plus,
                    'Add EMI',
                    () => push(context, const EmiFormScreen()),
                    primary: true,
                  ),
                  QuickAction(
                    LucideIcons.arrowUpRight,
                    'Lend',
                    () => newLoan(context, true),
                  ),
                  QuickAction(
                    LucideIcons.arrowDownLeft,
                    'Borrow',
                    () => newLoan(context, false),
                  ),
                  QuickAction(
                    LucideIcons.landmark,
                    'Add bank',
                    () => push(context, const AccountFormScreen()),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Appear(
          index: 1,
          child: Row(
            spacing: 10,
            children: [
              _Total('To receive', owed(true), () => goTo(1)),
              _Total('To pay', owed(false), () => goTo(1)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Not const: it has to rebuild when the vehicles change.
        // ignore: prefer_const_constructors
        Appear(index: 2, child: VehiclesCard()),
        const Section('EMIs'),
        if (store.emis.isEmpty)
          const Empty(
            LucideIcons.receiptText,
            'No EMIs yet.\nTap Add EMI to start.',
          ),
        for (final (i, e) in [...active, ...done].indexed)
          Appear(key: ValueKey(e.id), index: i + 2, child: EmiRow(e)),
        if (recent.isNotEmpty) ...[
          Section('History', action: 'View all', onAction: () => goTo(2)),
          for (final e in recent)
            EntryRow(e, onTap: () => openEntry(context, e)),
        ],
      ],
    );
  }
}

void showOverdue(BuildContext context) {
  final now = DateTime.now();
  final emis = store.emis.where((e) => e.isOverdue(now)).toList();
  final loans = store.loans.where((l) => l.isOverdue(now)).toList();
  final services = dueServices(now);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (emis.isEmpty && loans.isEmpty && services.isEmpty)
            const Empty(LucideIcons.check, 'Nothing is overdue.'),
          for (final e in emis) EmiRow(e),
          for (final l in loans) LoanRow(l),
          for (final (v, s) in services) DueServiceRow(v, s),
        ],
      ),
    ),
  );
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.paise, this.onTap);
  final String label;
  final int paise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Pressable(
      onTap: onTap,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              CountMoney(paise, size: 20),
            ],
          ),
        ),
      ),
    ),
  );
}

class EmiRow extends StatelessWidget {
  const EmiRow(this.emi, {super.key});
  final Emi emi;

  @override
  Widget build(BuildContext context) {
    final overdue = emi.isOverdue(DateTime.now());
    final next = emi.nextDue;
    return MoneyRow(
      title: emi.name,
      icon: LucideIcons.receiptText,
      subtitle: next == null
          ? 'Completed'
          : '${overdue ? 'Overdue since' : 'Due'} '
                '${DateFormat('d MMM').format(next)}',
      amount: money(emi.amount),
      caption: '${emi.paid}/${emi.totalMonths} paid',
      alert: overdue,
      onTap: () => push(context, EmiDetailScreen(emi.id!)),
    );
  }
}
