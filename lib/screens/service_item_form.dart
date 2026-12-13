import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import '../vehicle.dart';
import 'vehicle_form.dart';

/// Adds a service item, or edits its interval and starting point.
class ServiceItemFormScreen extends StatefulWidget {
  const ServiceItemFormScreen(this.vehicleId, {super.key, this.item});
  final int vehicleId;
  final ServiceItem? item;

  @override
  State<ServiceItemFormScreen> createState() => _ServiceItemFormScreenState();
}

class _ServiceItemFormScreenState extends State<ServiceItemFormScreen> {
  final _form = GlobalKey<FormState>();
  late final item = widget.item;
  late final _name = TextEditingController(text: item?.name);
  late final _everyKm = TextEditingController(text: '${item?.everyKm ?? ''}');
  late final _months = TextEditingController(
    text: '${item?.everyMonths ?? ''}',
  );
  late final _lastKm = TextEditingController(
    text:
        '${item?.lastKm ?? store.vehicle(widget.vehicleId)?.latest?.km ?? ''}',
  );
  late DateTime _lastDate = item?.lastDate ?? dateOnly(DateTime.now());

  @override
  void dispose() {
    for (final c in [_name, _everyKm, _months, _lastKm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    int? positive(TextEditingController c) {
      final n = int.tryParse(c.text);
      return n == null || n == 0 ? null : n;
    }

    final everyKm = positive(_everyKm);
    final months = positive(_months);
    if (everyKm == null && months == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a gap in km or months.')),
      );
      return;
    }
    final navigator = Navigator.of(context);
    final v = store.vehicle(widget.vehicleId)!;
    final saved = ServiceItem(
      id: item?.id ?? v.nextItemId,
      name: _name.text.trim(),
      everyKm: everyKm,
      everyMonths: months,
      lastKm: int.parse(_lastKm.text),
      lastDate: _lastDate,
    );
    await store.saveVehicle(
      v.copy(
        items: item == null
            ? [...v.items, saved]
            : [for (final i in v.items) i.id == saved.id ? saved : i],
      ),
    );
    navigator.pop();
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'Remove ${item!.name}?', 'Remove')) return;
    if (!mounted) return;
    Navigator.pop(context);
    final v = store.vehicle(widget.vehicleId)!;
    await store.saveVehicle(
      v.copy(
        items: [
          for (final i in v.items)
            if (i.id != item!.id) i,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(item == null ? 'Add service item' : 'Edit service item'),
      actions: [
        if (item != null)
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(LucideIcons.trash2),
            onPressed: _delete,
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
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (s) => s!.trim().isEmpty ? 'Enter a name' : null,
            ),
            NumberField(_everyKm, 'Every how many km'),
            NumberField(
              _months,
              'Every how many months',
              helper: 'Fill either or both. The one reached first counts.',
            ),
            NumberField(_lastKm, 'Last done at km', required: true),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                title: const Text('Last done on'),
                subtitle: Text(DateFormat('d MMMM yyyy').format(_lastDate)),
                trailing: const Icon(LucideIcons.calendarDays),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _lastDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _lastDate = d);
                },
              ),
            ),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    ),
  );
}
