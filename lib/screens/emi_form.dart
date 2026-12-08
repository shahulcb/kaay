import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';

class EmiFormScreen extends StatefulWidget {
  const EmiFormScreen({super.key, this.emi});
  final Emi? emi;

  @override
  State<EmiFormScreen> createState() => _EmiFormScreenState();
}

class _EmiFormScreenState extends State<EmiFormScreen> {
  final _form = GlobalKey<FormState>();
  late final e = widget.emi;
  late final _name = TextEditingController(text: e?.name);
  late final _lender = TextEditingController(text: e?.lender);
  late final _amount = TextEditingController(
    text: e == null
        ? ''
        : (e!.amount / 100).toStringAsFixed(e!.amount % 100 == 0 ? 0 : 2),
  );
  late final _total = TextEditingController(text: e?.totalMonths.toString());
  late final _paid = TextEditingController(text: '${e?.paid ?? 0}');
  late DateTime _next = e?.nextDue ?? dateOnly(DateTime.now());
  late int? _accountId = e?.accountId;
  bool _dateChanged = false;

  @override
  void dispose() {
    for (final c in [_name, _lender, _amount, _total, _paid]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _next,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() {
        _next = d;
        _dateChanged = true;
      });
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final paid = int.parse(_paid.text);
    // Keep the history, dropping the newest entries if the paid count was lowered below it.
    var history = e?.payments ?? <DateTime>[];
    if (paid < history.length) history = history.sublist(0, paid);
    // A closed EMI has no next date, so keep its schedule unless one was picked.
    final keepSchedule = e != null && !_dateChanged && paid == e!.paid;
    final navigator = Navigator.of(context);
    await store.saveEmi(
      Emi(
        id: e?.id,
        name: _name.text.trim(),
        lender: _lender.text.trim(),
        amount: parsePaise(_amount.text)!,
        dueDay: e != null && !_dateChanged ? e!.dueDay : _next.day,
        totalMonths: int.parse(_total.text),
        paidBefore: paid - history.length,
        firstMonth: keepSchedule
            ? e!.firstMonth
            : DateTime(_next.year, _next.month - history.length),
        accountId: _accountId,
        payments: history,
      ),
    );
    navigator.pop();
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? type,
    String? Function(String)? check,
    String? prefix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c,
      keyboardType: type,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: label, prefixText: prefix),
      validator: check == null ? null : (v) => check(v!.trim()),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(e == null ? 'Add EMI' : 'Edit EMI')),
    body: Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          children: [
            _field(
              _name,
              'Name (e.g. Car loan)',
              check: (v) => v.isEmpty ? 'Enter a name' : null,
            ),
            _field(
              _amount,
              'Monthly amount',
              prefix: '₹ ',
              type: const TextInputType.numberWithOptions(decimal: true),
              check: (v) => (parsePaise(v) ?? 0) > 0 ? null : 'Enter an amount',
            ),
            _field(
              _total,
              'Total months',
              type: TextInputType.number,
              check: (v) {
                final n = int.tryParse(v);
                return n != null && n > 0 && n <= 600 ? null : 'Enter 1 to 600';
              },
            ),
            _field(
              _paid,
              'Months already paid',
              type: TextInputType.number,
              check: (v) {
                final n = int.tryParse(v);
                final total = int.tryParse(_total.text) ?? 0;
                return n != null && n >= 0 && n <= total
                    ? null
                    : 'Enter 0 to total months';
              },
            ),
            Card(
              child: ListTile(
                title: const Text('Next due date'),
                subtitle: Text(DateFormat('d MMMM yyyy').format(_next)),
                trailing: const Icon(LucideIcons.calendarDays),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 2),
            _field(_lender, 'Lender (optional)'),
            DropdownButtonFormField<int?>(
              initialValue: _accountId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Debited from'),
              items: [
                const DropdownMenuItem(value: null, child: Text('No account')),
                for (final a in store.accounts)
                  DropdownMenuItem(value: a.id, child: Text(a.label)),
              ],
              onChanged: (v) => _accountId = v,
            ),
            if (store.accounts.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Add banks in the Accounts tab to link them here.'),
              ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    ),
  );
}
