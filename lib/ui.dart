import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'models.dart';

const lime = Color(0xFFCCF88A);
const ink = Color(0xFF111411);

/// The darker outline green of the logo.
const leaf = Color(0xFF527649);

ThemeData appTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final text = dark ? const Color(0xFFF2F4F0) : ink;
  final soft = dark ? const Color(0xFF1B1F1A) : const Color(0xFFF3F6F4);
  final page = dark ? const Color(0xFF0F110E) : Colors.white;
  final line = dark ? const Color(0xFF2B3029) : const Color(0xFFE6EAE7);
  final scheme = ColorScheme.fromSeed(seedColor: leaf, brightness: b).copyWith(
    primary: dark ? lime : leaf,
    onPrimary: dark ? ink : Colors.white,
    surface: page,
    onSurface: text,
    onSurfaceVariant: dark ? const Color(0xFFA3AAA0) : const Color(0xFF6B726B),
    surfaceContainerLow: soft,
    surfaceContainer: soft,
    surfaceContainerHigh: soft,
    surfaceContainerHighest: soft,
    outlineVariant: line,
    secondaryContainer: lime,
    onSecondaryContainer: ink,
  );
  const pill = StadiumBorder();
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: page,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(LucideIcons.arrowLeft),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: text,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: soft,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: soft,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: lime,
        foregroundColor: ink,
        minimumSize: const Size.fromHeight(56),
        shape: pill,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      showCheckmark: false,
      selectedColor: lime,
      backgroundColor: page,
      side: BorderSide(color: line),
      labelStyle: TextStyle(color: _ChipText(text)),
    ),
  );
}

/// Chips stay dark-on-lime when selected, in both themes.
class _ChipText extends WidgetStateColor {
  _ChipText(this.normal) : super(normal.toARGB32());
  final Color normal;

  @override
  Color resolve(Set<WidgetState> states) =>
      states.contains(WidgetState.selected) ? ink : normal;
}

bool _still(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

/// Fades and slides its child in, a little later for each [index].
class Appear extends StatelessWidget {
  const Appear({super.key, this.index = 0, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = 45 * index.clamp(0, 8);
    final total = 320 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _still(context) ? Duration.zero : Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

/// An amount that counts up to its value.
class CountMoney extends StatelessWidget {
  const CountMoney(this.paise, {super.key, this.size = 40});
  final int paise;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: paise.toDouble()),
    duration: _still(context)
        ? Duration.zero
        : const Duration(milliseconds: 700),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        // Whole rupees while counting, so the text does not jitter.
        money(v == paise ? paise : v.round() ~/ 100 * 100),
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
        ),
      ),
    ),
  );
}

/// Shrinks slightly while pressed.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 110),
        child: widget.child,
      ),
    ),
  );
}

class CircleButton extends StatelessWidget {
  const CircleButton(
    this.icon,
    this.label,
    this.onTap, {
    super.key,
    this.badge = 0,
    this.color,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Pressable(
      onTap: onTap,
      child: Badge(
        isLabelVisible: badge > 0,
        label: Text('$badge'),
        backgroundColor: lime,
        textColor: ink,
        child: CircleAvatar(
          radius: 24,
          backgroundColor: color ?? Theme.of(context).colorScheme.surface,
          foregroundColor: color == null
              ? Theme.of(context).colorScheme.onSurface
              : ink,
          child: Icon(icon, size: 22),
        ),
      ),
    ),
  );
}

/// Large pill with a caption under it, as on the home panel.
class QuickAction extends StatelessWidget {
  const QuickAction(
    this.icon,
    this.label,
    this.onTap, {
    super.key,
    this.primary = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Pressable(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              height: 48,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: ShapeDecoration(
                color: primary ? lime : scheme.surface,
                shape: StadiumBorder(
                  side: primary
                      ? BorderSide.none
                      : BorderSide(color: scheme.outlineVariant),
                ),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: primary ? ink : scheme.onSurface),
            ),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

/// The soft rounded block that holds a headline amount.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(32),
    ),
    child: child,
  );
}

String initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  return words
      .take(2)
      .map((w) => w.characters.take(1).toString())
      .join()
      .toUpperCase();
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.icon, this.radius = 22});
  final String name;
  final IconData? icon;
  final double radius;

  static const _colors = [
    Color(0xFF1F5C4A),
    Color(0xFF1B1D1B),
    Color(0xFF527649),
    Color(0xFF8A3B62),
    Color(0xFF35548A),
    Color(0xFF8A5A2B),
  ];

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor:
        _colors[name.codeUnits.fold(0, (a, b) => a + b) % _colors.length],
    foregroundColor: Colors.white,
    child: icon != null
        ? Icon(icon, size: radius)
        : Text(initials(name), style: TextStyle(fontSize: radius * .65)),
  );
}

/// Avatar, name and detail on the left; amount and its kind on the right.
class MoneyRow extends StatelessWidget {
  const MoneyRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.caption,
    this.icon,
    this.alert = false,
    this.onTap,
  });
  final String title, subtitle, amount, caption;
  final IconData? icon;
  final bool alert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Avatar(title, icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: small),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amount,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: alert ? scheme.error : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(caption, style: small),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const kindNames = {
  EntryKind.emi: 'EMI',
  EntryKind.lent: 'Lent',
  EntryKind.borrowed: 'Borrowed',
  EntryKind.repayment: 'Repayment',
};

class EntryRow extends StatelessWidget {
  const EntryRow(this.entry, {super.key, this.onTap});
  final Entry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MoneyRow(
    title: entry.title,
    icon: entry.kind == EntryKind.emi ? LucideIcons.receiptText : null,
    subtitle: DateFormat('d MMM').format(entry.on),
    amount: '${entry.incoming ? '+' : '-'}${money(entry.amount)}',
    caption: kindNames[entry.kind]!,
    onTap: onTap,
  );
}

/// Padded list that leaves room above the bottom bar.
class Page extends StatelessWidget {
  const Page({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
    children: children,
  );
}

class Section extends StatelessWidget {
  const Section(this.text, {super.key, this.color, this.action, this.onAction});
  final String text;
  final Color? color;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 0, 4),
    child: Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            child: Text('$action ›'),
          ),
      ],
    ),
  );
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Appear(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            child: Icon(icon, size: 30),
          ),
          const SizedBox(height: 14),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

/// A short tick that pops up after money is recorded.
void celebrate(BuildContext context) {
  if (_still(context)) return;
  final entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          builder: (_, v, _) => Opacity(
            opacity: v < .75 ? 1 : (1 - v) * 4,
            child: Transform.scale(
              scale: Curves.elasticOut.transform((v * 1.4).clamp(0, 1)),
              child: const CircleAvatar(
                radius: 52,
                backgroundColor: lime,
                child: Icon(LucideIcons.check, size: 64, color: ink),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  Future<void>.delayed(const Duration(milliseconds: 950), entry.remove);
}

Future<bool> confirm(BuildContext context, String title, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

void push(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

/// Rupee text to paise; null if it is not a non-negative number.
int? parsePaise(String s) {
  final v = double.tryParse(s.replaceAll(',', '').trim());
  return v == null || v < 0 || !v.isFinite ? null : (v * 100).round();
}
