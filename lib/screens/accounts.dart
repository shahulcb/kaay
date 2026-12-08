import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import 'home.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) => Page(
    children: [
      if (store.accounts.isEmpty)
        const Empty(
          LucideIcons.landmark,
          'No bank accounts yet.\nTap + to add one.',
        ),
      for (final a in store.accounts) _AccountCard(a),
    ],
  );
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.account);
  final Account account;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final linked = store.emis
        .where((e) => e.accountId == account.id && !e.isClosed)
        .toList();
    var monthly = 0;
    var due = 0;
    for (final e in linked) {
      monthly += e.amount;
      due += e.amount * e.unpaidUntil(monthEnd).length;
    }
    final short = account.balance == null ? 0 : due - account.balance!;

    return Card(
      child: ExpansionTile(
        shape: const Border(),
        title: Text(account.label),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (account.nickname.isNotEmpty) Text(account.nickname),
            Text('${money(monthly)} a month · ${money(due)} still due'),
            if (account.balance != null)
              Text('Balance ${money(account.balance!)}'),
            if (short > 0)
              Text(
                'Short by ${money(short)}',
                style: TextStyle(color: theme.colorScheme.error),
              ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        children: [
          for (final e in linked) EmiRow(e),
          TextButton.icon(
            icon: const Icon(LucideIcons.squarePen),
            label: const Text('Edit account'),
            onPressed: () => push(context, AccountFormScreen(account: account)),
          ),
        ],
      ),
    );
  }
}

class AccountFormScreen extends StatefulWidget {
  const AccountFormScreen({super.key, this.account});
  final Account? account;

  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  final _form = GlobalKey<FormState>();
  late final a = widget.account;
  late final _bank = TextEditingController(text: a?.bank);
  late final _nickname = TextEditingController(text: a?.nickname);
  late final _last4 = TextEditingController(text: a?.last4);
  late final _balance = TextEditingController(
    text: a?.balance == null
        ? ''
        : (a!.balance! / 100).toStringAsFixed(a!.balance! % 100 == 0 ? 0 : 2),
  );

  @override
  void dispose() {
    for (final c in [_bank, _nickname, _last4, _balance]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    await store.saveAccount(
      Account(
        id: a?.id,
        bank: _bank.text.trim(),
        nickname: _nickname.text.trim(),
        last4: _last4.text,
        balance: parsePaise(_balance.text),
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(a == null ? 'Add account' : 'Edit account'),
      actions: [
        if (a != null)
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(LucideIcons.trash2),
            onPressed: () async {
              if (!await confirm(
                context,
                'Delete ${a!.label}? Its EMIs are kept.',
                'Delete',
              )) {
                return;
              }
              if (context.mounted) Navigator.pop(context);
              await store.deleteAccount(a!.id!);
            },
          ),
      ],
    ),
    body: Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          spacing: 12,
          children: [
            TextFormField(
              controller: _bank,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Bank name'),
              validator: (v) =>
                  v!.trim().isEmpty ? 'Enter the bank name' : null,
            ),
            TextFormField(
              controller: _nickname,
              decoration: const InputDecoration(
                labelText: 'Nickname (optional)',
              ),
            ),
            TextFormField(
              controller: _last4,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(
                labelText: 'Last 4 digits (optional)',
              ),
            ),
            TextFormField(
              controller: _balance,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Balance (optional)',
                prefixText: '₹ ',
              ),
              validator: (v) => v!.trim().isEmpty || parsePaise(v) != null
                  ? null
                  : 'Enter a number',
            ),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    ),
  );
}
