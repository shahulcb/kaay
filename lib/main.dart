import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import 'notifications.dart';
import 'screens/accounts.dart';
import 'screens/emi_form.dart';
import 'screens/history.dart';
import 'screens/home.dart';
import 'screens/loans.dart';
import 'screens/update.dart';
import 'screens/vehicle_form.dart';
import 'store.dart';
import 'ui.dart';
import 'updates.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Notifications.init();
  await store.open();
  runApp(const EmiApp());
}

class EmiApp extends StatelessWidget {
  const EmiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'കായ്',
    debugShowCheckedModeBanner: false,
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    builder: (context, child) => LockGate(child: child!),
    home: const Shell(),
  );
}

/// Covers the whole app until the phone's own authentication succeeds.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> {
  late bool _locked = store.appLock;
  bool _busy = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (store.appLock && !_busy) setState(() => _locked = true);
      },
      onShow: () {
        // Roll the overdue and upcoming reminders forward.
        store.reschedule();
        if (_locked) _unlock();
      },
    );
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy) return;
    _busy = true;
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'Unlock your EMIs',
      );
      if (ok && mounted) setState(() => _locked = false);
    } catch (_) {
      // Stay locked; the button retries.
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ExcludeSemantics(excluding: _locked, child: widget.child),
      if (_locked)
        Positioned.fill(
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            child: Center(
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(160, 52)),
                icon: const Icon(LucideIcons.lockOpen),
                label: const Text('Unlock'),
                onPressed: _unlock,
              ),
            ),
          ),
        ),
    ],
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    Notifications.requestPermission().then((_) => store.reschedule());
    dailyCheck().then((update) {
      if (update != null && mounted) push(context, UpdateScreen(update));
    });
  }

  void _go(int tab) => setState(() => _tab = tab);

  void _add() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) {
      Widget option(IconData icon, String label, VoidCallback run) =>
          QuickAction(icon, label, () {
            Navigator.pop(sheet);
            run();
          });
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          child: Row(
            children: [
              option(
                LucideIcons.receiptText,
                'EMI',
                () => push(context, const EmiFormScreen()),
              ),
              option(
                LucideIcons.arrowUpRight,
                'Lend',
                () => newLoan(context, true),
              ),
              option(
                LucideIcons.arrowDownLeft,
                'Borrow',
                () => newLoan(context, false),
              ),
              option(
                LucideIcons.landmark,
                'Bank',
                () => push(context, const AccountFormScreen()),
              ),
              option(
                LucideIcons.bike,
                'Vehicle',
                () => push(context, const VehicleFormScreen()),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _item(int tab, IconData icon, String label) {
    final scheme = Theme.of(context).colorScheme;
    final on = _tab == tab;
    final color = on ? scheme.onSurface : scheme.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        selected: on,
        child: Pressable(
          onTap: () => _go(tab),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: on ? 1.15 : 1,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: Icon(icon, color: color),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  fontWeight: on ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Back returns to Home before leaving the app.
    canPop: _tab == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _go(0);
    },
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        appBar: _tab == 0
            ? null
            : AppBar(
                title: Text(
                  const ['', 'Lend & Borrow', 'History', 'Accounts'][_tab],
                ),
              ),
        body: SafeArea(
          bottom: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            // Keys keep each tab's state while the store rebuilds it.
            child: switch (_tab) {
              0 => HomeScreen(key: const ValueKey(0), goTo: _go),
              // ignore: prefer_const_constructors
              1 => LoansScreen(key: const ValueKey(1)),
              // ignore: prefer_const_constructors
              2 => HistoryScreen(key: const ValueKey(2)),
              // ignore: prefer_const_constructors
              _ => AccountsScreen(key: const ValueKey(3)),
            },
          ),
        ),
        bottomNavigationBar: Material(
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: Row(
                children: [
                  _item(0, LucideIcons.house, 'Home'),
                  _item(1, LucideIcons.handCoins, 'Lending'),
                  Expanded(
                    child: Center(
                      child: CircleButton(
                        LucideIcons.plus,
                        'Add',
                        _add,
                        color: lime,
                      ),
                    ),
                  ),
                  _item(2, LucideIcons.history, 'History'),
                  _item(3, LucideIcons.landmark, 'Accounts'),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
