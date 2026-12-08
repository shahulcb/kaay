import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../ui.dart';

/// Applies one keypad press to the typed amount.
String typeAmount(String text, String key) {
  if (key == '⌫') {
    return text.isEmpty ? '' : text.substring(0, text.length - 1);
  }
  if (key == '.') {
    if (text.contains('.')) return text;
    return text.isEmpty ? '0.' : '$text.';
  }
  final dot = text.indexOf('.');
  if (dot >= 0) return text.length - dot > 2 ? text : '$text$key';
  if (text == '0') return key;
  return text.length >= 9 ? text : '$text$key';
}

/// "123456.5" -> "₹1,23,456.5", keeping what has been typed after the point.
String showAmount(String text) {
  final parts = text.split('.');
  final whole = NumberFormat.decimalPattern('en_IN')
      .format(int.tryParse(parts.first) ?? 0);
  return '₹$whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}

/// Keypad entry. Pops with the amount in paise.
class AmountScreen extends StatefulWidget {
  const AmountScreen({
    super.key,
    required this.title,
    required this.action,
    this.initial,
    this.max,
  });
  final String title;
  final String action;
  final int? initial;
  final int? max;

  static Future<int?> ask(
    BuildContext context, {
    required String title,
    required String action,
    int? initial,
    int? max,
  }) => Navigator.push<int>(
    context,
    MaterialPageRoute(
      builder: (_) => AmountScreen(
        title: title,
        action: action,
        initial: initial,
        max: max,
      ),
    ),
  );

  @override
  State<AmountScreen> createState() => _AmountScreenState();
}

class _AmountScreenState extends State<AmountScreen> {
  late String _text = widget.initial == null ? '' : _plain(widget.initial!);

  static String _plain(int paise) =>
      (paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = parsePaise(_text) ?? 0;
    final max = widget.max;
    final tooMuch = max != null && value > max;
    final quick = [
      if (max != null) max,
      for (final r in [500, 1000, 2000, 5000, 10000])
        if (max == null || r * 100 < max) r * 100,
    ];

    Widget key(String k) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Pressable(
          onTap: () => setState(() => _text = typeAmount(_text, k)),
          child: Container(
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: scheme.surfaceContainer,
              shape: const StadiumBorder(),
            ),
            child: k == '⌫'
                ? const Icon(LucideIcons.delete, semanticLabel: 'Delete')
                : Text(k, style: const TextStyle(fontSize: 22)),
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            children: [
              Expanded(
                flex: 3,
                child: Panel(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 120),
                          transitionBuilder: (c, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(
                              scale: Tween(begin: .94, end: 1.0).animate(a),
                              child: c,
                            ),
                          ),
                          child: Text(
                            showAmount(_text),
                            key: ValueKey(_text),
                            style: const TextStyle(
                              fontSize: 44,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          tooMuch
                              ? 'Only ${money(max)} is left'
                              : 'Enter amount',
                          style: TextStyle(
                            color: tooMuch
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final q in quick)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(q == max ? 'Full ${money(q)}' : money(q)),
                          onPressed: () => setState(() => _text = _plain(q)),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    for (final row in const [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9'],
                      ['.', '0', '⌫'],
                    ])
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: row.map(key).toList(),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: value > 0 && !tooMuch
                    ? () => Navigator.pop(context, value)
                    : null,
                child: Text(widget.action),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
