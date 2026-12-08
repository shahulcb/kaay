import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'emi_detail.dart';
import 'loan_detail.dart';

void openEntry(BuildContext context, Entry e) => push(
  context,
  e.emiId != null ? EmiDetailScreen(e.emiId!) : LoanDetailScreen(e.loanId!),
);

String dayLabel(DateTime d, DateTime now) {
  final day = dateOnly(d);
  if (day == dateOnly(now)) return 'Today';
  if (day == DateTime(now.year, now.month, now.day - 1)) return 'Yesterday';
  return DateFormat('d MMMM yyyy').format(d);
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  EntryKind? _filter;

  @override
  Widget build(BuildContext context) {
    final entries = history(
      store.emis,
      store.loans,
    ).where((e) => _filter == null || e.kind == _filter).toList();
    final now = DateTime.now();
    final rows = <Widget>[];
    String? last;
    for (final (i, e) in entries.indexed) {
      final label = dayLabel(e.on, now);
      if (label != last) {
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
            child: Row(
              children: [
                Text(label, style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 12),
                const Expanded(child: Divider()),
              ],
            ),
          ),
        );
        last = label;
      }
      rows.add(
        Appear(
          key: ValueKey((_filter, i)),
          index: i,
          child: EntryRow(e, onTap: () => openEntry(context, e)),
        ),
      );
    }

    return Page(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              for (final kind in [null, ...EntryKind.values])
                ChoiceChip(
                  label: Text(kind == null ? 'All' : kindNames[kind]!),
                  selected: _filter == kind,
                  onSelected: (_) => setState(() => _filter = kind),
                ),
            ],
          ),
        ),
        if (entries.isEmpty)
          const Empty(LucideIcons.history, 'No payments recorded yet.'),
        ...rows,
      ],
    );
  }
}
