import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'amount.dart';

class LoanFormScreen extends StatefulWidget {
  const LoanFormScreen({
    super.key,
    this.loan,
    this.lent = true,
    this.amount = 0,
    this.person,
  });
  final Loan? loan;
  final bool lent;
  final int amount;
  final String? person;

  @override
  State<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends State<LoanFormScreen> {
  final _form = GlobalKey<FormState>();
  late final l = widget.loan;
  late final bool _lent = l?.lent ?? widget.lent;
  late int _amount = l?.amount ?? widget.amount;
  late DateTime _date = l?.date ?? DateTime.now();
  late DateTime? _due = l?.dueDate;
  late final _person = TextEditingController(text: l?.person ?? widget.person);
  final _personFocus = FocusNode();
  late final _note = TextEditingController(text: l?.note);

  @override
  void dispose() {
    _person.dispose();
    _personFocus.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );

  Future<void> _changeAmount() async {
    final v = await AmountScreen.ask(
      context,
      title: 'Amount',
      action: 'Done',
      initial: _amount,
    );
    if (v == null || !mounted) return;
    if (v < (l?.repaid ?? 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${money(l!.repaid)} is already repaid.')),
      );
      return;
    }
    setState(() => _amount = v);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    // Reuse the saved spelling, so one person stays one entry in the list.
    final typed = _person.text.trim();
    final known = people(store.loans.where((x) => x.id != l?.id).toList())
        .where((p) => p.key == personKey(typed))
        .firstOrNull;
    if (l == null) celebrate(context);
    await store.saveLoan(
      Loan(
        id: l?.id,
        person: known?.name ?? typed,
        lent: _lent,
        amount: _amount,
        date: _date,
        dueDate: _due,
        note: _note.text.trim(),
        repayments: l?.repayments ?? const [],
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('d MMMM yyyy');
    return Scaffold(
      appBar: AppBar(title: Text(_lent ? 'Money lent' : 'Money borrowed')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Column(
            spacing: 12,
            children: [
              Pressable(
                onTap: _changeAmount,
                child: Panel(
                  child: Column(
                    children: [
                      CountMoney(_amount),
                      const Text('Tap to change'),
                    ],
                  ),
                ),
              ),
              _NameField(
                controller: _person,
                focusNode: _personFocus,
                label: _lent ? 'Who did you give it to?' : 'Who gave it?',
              ),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Date'),
                      subtitle: Text(fmt.format(_date)),
                      trailing: const Icon(LucideIcons.calendarDays),
                      onTap: () async {
                        final d = await _pick(_date);
                        if (d != null) setState(() => _date = d);
                      },
                    ),
                    ListTile(
                      title: const Text('Return by (for reminders)'),
                      subtitle: Text(
                        _due == null ? 'Not set' : fmt.format(_due!),
                      ),
                      trailing: _due == null
                          ? const Icon(LucideIcons.calendarClock)
                          : IconButton(
                              tooltip: 'Clear return date',
                              icon: const Icon(LucideIcons.x),
                              onPressed: () => setState(() => _due = null),
                            ),
                      onTap: () async {
                        final d = await _pick(_due ?? dateOnly(DateTime.now()));
                        if (d != null) setState(() => _due = d);
                      },
                    ),
                  ],
                ),
              ),
              TextFormField(
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              FilledButton(onPressed: _save, child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
  }
}

/// A name box that suggests people entered before.
class _NameField extends StatelessWidget {
  const _NameField({
    required this.controller,
    required this.focusNode,
    required this.label,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => RawAutocomplete<String>(
      textEditingController: controller,
      focusNode: focusNode,
      optionsBuilder: (value) {
        final typed = personKey(value.text);
        return [
          for (final p in people(store.loans))
            if (p.key.contains(typed) && p.key != typed) p.name,
        ];
      },
      fieldViewBuilder: (context, c, focus, submit) => TextFormField(
        controller: c,
        focusNode: focus,
        textCapitalization: TextCapitalization.words,
        onFieldSubmitted: (_) => focus.unfocus(),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(LucideIcons.userRound),
        ),
        validator: (v) => v!.trim().isEmpty ? 'Enter a name' : null,
      ),
      optionsViewBuilder: (context, select, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          color: Theme.of(context).colorScheme.surface,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth, maxHeight: 220),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final name in options)
                  ListTile(
                    leading: Avatar(name, radius: 18),
                    title: Text(name),
                    onTap: () {
                      select(name);
                      focusNode.unfocus();
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
