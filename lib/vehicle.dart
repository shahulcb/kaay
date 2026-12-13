import 'dart:convert';

import 'models.dart';

enum VehicleType { bike, car, other }

enum Due { ok, soon, now }

/// How far ahead a service is announced.
const soonKm = 300;
const soonDays = 7;

/// Items that repeat more often than this only alert once they are due.
const shortGapKm = 1500;

/// Calendar days from [a] to [b], unaffected by clock changes.
int daysFrom(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// An odometer reading.
class Reading {
  const Reading(this.on, this.km);
  final DateTime on;
  final int km;
}

/// Something that has to be done again after a distance, a time, or both.
class ServiceItem {
  const ServiceItem({
    required this.id,
    required this.name,
    this.everyKm,
    this.everyMonths,
    required this.lastKm,
    required this.lastDate,
  });

  /// Unique within its vehicle.
  final int id;
  final String name;
  final int? everyKm;
  final int? everyMonths;

  /// When it was last done, as entered with the item. Later service logs win.
  final int lastKm;
  final DateTime lastDate;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'everyKm': everyKm,
    'everyMonths': everyMonths,
    'lastKm': lastKm,
    'lastDate': lastDate.toIso8601String(),
  };

  factory ServiceItem.fromMap(Map<String, Object?> m) => ServiceItem(
    id: m['id'] as int,
    name: m['name'] as String,
    everyKm: m['everyKm'] as int?,
    everyMonths: m['everyMonths'] as int?,
    lastKm: m['lastKm'] as int,
    lastDate: DateTime.parse(m['lastDate'] as String),
  );
}

/// One visit to the workshop, or a job done at home.
class ServiceLog {
  const ServiceLog({
    required this.on,
    required this.km,
    required this.itemIds,
    required this.names,
    this.cost,
    this.workshop = '',
    this.note = '',
  });
  final DateTime on;
  final int km;
  final List<int> itemIds;

  /// Kept so the history still reads well after an item is renamed or removed.
  final List<String> names;
  final int? cost;
  final String workshop;
  final String note;

  Map<String, Object?> toMap() => {
    'on': on.toIso8601String(),
    'km': km,
    'itemIds': itemIds,
    'names': names,
    'cost': cost,
    'workshop': workshop,
    'note': note,
  };

  factory ServiceLog.fromMap(Map<String, Object?> m) => ServiceLog(
    on: DateTime.parse(m['on'] as String),
    km: m['km'] as int,
    itemIds: List<int>.from(m['itemIds'] as List),
    names: List<String>.from(m['names'] as List),
    cost: m['cost'] as int?,
    workshop: m['workshop'] as String,
    note: m['note'] as String,
  );
}

/// Where one item stands.
class ItemStatus {
  const ItemStatus({
    required this.item,
    required this.due,
    required this.dueOn,
    required this.soonOn,
    this.dueKm,
    this.kmLeft,
  });
  final ServiceItem item;
  final Due due;

  /// Expected due day; null when there is nothing to estimate it from.
  final DateTime? dueOn;

  /// Day of the early alert, if it has one.
  final DateTime? soonOn;
  final int? dueKm;

  /// Distance left at the latest reading; negative once passed.
  final int? kmLeft;
}

class Vehicle {
  Vehicle({
    this.id,
    required this.name,
    this.type = VehicleType.bike,
    this.regNo = '',
    this.model = '',
    this.fuel = '',
    this.purchased,
    this.dailyKm = 20,
    this.readings = const [],
    this.items = const [],
    this.logs = const [],
  });

  final int? id;
  final String name;
  final VehicleType type;
  final String regNo;
  final String model;
  final String fuel;
  final DateTime? purchased;

  /// The owner's guess, used until the readings can tell.
  final int dailyKm;

  /// Readings typed by the owner. Service logs add their own.
  final List<Reading> readings;
  final List<ServiceItem> items;
  final List<ServiceLog> logs;

  /// Every known reading, oldest first.
  List<Reading> get allReadings =>
      [...readings, for (final l in logs) Reading(l.on, l.km)]..sort((a, b) {
        final byDay = daysFrom(b.on, a.on);
        return byDay != 0 ? byDay : a.km.compareTo(b.km);
      });

  Reading? get latest => allReadings.lastOrNull;

  /// Distance per day, from the last three months of readings when they span
  /// at least a week, otherwise [dailyKm].
  double get kmPerDay {
    final all = allReadings;
    if (all.length > 1) {
      final last = all.last;
      final from = all.firstWhere(
        (r) => daysFrom(r.on, last.on) <= 90,
        orElse: () => last,
      );
      // Fall back to the oldest reading if the recent ones are too close.
      final first = daysFrom(from.on, last.on) >= 7 ? from : all.first;
      final days = daysFrom(first.on, last.on);
      if (days >= 7 && last.km > first.km) return (last.km - first.km) / days;
    }
    return dailyKm.toDouble();
  }

  /// Latest done km and date of [item], from the item itself or the logs.
  (int, DateTime) lastDone(ServiceItem item) {
    var km = item.lastKm;
    var on = item.lastDate;
    for (final l in logs) {
      if (!l.itemIds.contains(item.id)) continue;
      if (l.km > km) km = l.km;
      if (l.on.isAfter(on)) on = l.on;
    }
    return (km, on);
  }

  ItemStatus status(ServiceItem item, DateTime now) {
    final today = dateOnly(now);
    final (doneKm, doneOn) = lastDone(item);
    final reading = latest;
    final rate = kmPerDay;

    final dueKm = item.everyKm == null ? null : doneKm + item.everyKm!;
    final kmLeft = dueKm == null || reading == null ? null : dueKm - reading.km;

    DateTime? byKm, byKmSoon, byTime, byTimeSoon;
    if (kmLeft != null) {
      if (rate > 0) {
        byKm = addDays(reading!.on, (kmLeft / rate).ceil());
        if (item.everyKm! >= shortGapKm) {
          byKmSoon = addDays(reading.on, ((kmLeft - soonKm) / rate).ceil());
        }
      } else if (kmLeft <= 0) {
        byKm = reading!.on;
      }
    }
    final months = item.everyMonths;
    if (months != null) {
      byTime = dayInMonth(doneOn.year, doneOn.month + months, doneOn.day);
      byTimeSoon = addDays(byTime, -soonDays);
    }

    DateTime? first(DateTime? a, DateTime? b) =>
        a == null || (b != null && b.isBefore(a)) ? b : a;
    final dueOn = first(byKm, byTime);
    var soonOn = first(byKmSoon, byTimeSoon);
    // An early alert on or after the due day says nothing new.
    if (soonOn != null && dueOn != null && !soonOn.isBefore(dueOn)) {
      soonOn = null;
    }

    final passed =
        (kmLeft != null && kmLeft <= 0) ||
        (dueOn != null && !dueOn.isAfter(today));
    final near = soonOn != null && !soonOn.isAfter(today);

    return ItemStatus(
      item: item,
      due: passed
          ? Due.now
          : near
          ? Due.soon
          : Due.ok,
      dueOn: dueOn,
      soonOn: soonOn,
      dueKm: dueKm,
      kmLeft: kmLeft,
    );
  }

  /// Every item, the most urgent first.
  List<ItemStatus> statuses(DateTime now) =>
      [for (final i in items) status(i, now)]..sort((a, b) {
        final byDue = b.due.index.compareTo(a.due.index);
        if (byDue != 0) return byDue;
        return (a.dueOn ?? DateTime(9999)).compareTo(b.dueOn ?? DateTime(9999));
      });

  int get nextItemId => items.fold(0, (max, i) => i.id > max ? i.id : max) + 1;

  /// Records today's odometer. A lower value corrects earlier typing mistakes.
  Vehicle withReading(Reading r) => copy(
    readings: [
      for (final x in readings)
        if (x.km <= r.km && daysFrom(x.on, r.on) != 0) x,
      r,
    ],
  );

  Vehicle copy({
    String? name,
    VehicleType? type,
    String? regNo,
    String? model,
    String? fuel,
    DateTime? Function()? purchased,
    int? dailyKm,
    List<Reading>? readings,
    List<ServiceItem>? items,
    List<ServiceLog>? logs,
  }) => Vehicle(
    id: id,
    name: name ?? this.name,
    type: type ?? this.type,
    regNo: regNo ?? this.regNo,
    model: model ?? this.model,
    fuel: fuel ?? this.fuel,
    purchased: purchased == null ? this.purchased : purchased(),
    dailyKm: dailyKm ?? this.dailyKm,
    readings: readings ?? this.readings,
    items: items ?? this.items,
    logs: logs ?? this.logs,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'type': type.name,
    'regNo': regNo,
    'model': model,
    'fuel': fuel,
    'purchased': purchased?.toIso8601String(),
    'dailyKm': dailyKm,
    'readings': jsonEncode([
      for (final r in readings) [r.on.toIso8601String(), r.km],
    ]),
    'items': jsonEncode([for (final i in items) i.toMap()]),
    'logs': jsonEncode([for (final l in logs) l.toMap()]),
  };

  factory Vehicle.fromMap(Map<String, Object?> m) => Vehicle(
    id: m['id'] as int?,
    name: m['name'] as String,
    type: VehicleType.values.byName(m['type'] as String),
    regNo: m['regNo'] as String,
    model: m['model'] as String,
    fuel: m['fuel'] as String,
    purchased: m['purchased'] == null
        ? null
        : DateTime.parse(m['purchased'] as String),
    dailyKm: m['dailyKm'] as int,
    readings: [
      for (final r in jsonDecode(m['readings'] as String) as List)
        Reading(DateTime.parse(r[0] as String), r[1] as int),
    ],
    items: [
      for (final i in jsonDecode(m['items'] as String) as List)
        ServiceItem.fromMap(Map.from(i as Map)),
    ],
    logs: [
      for (final l in jsonDecode(m['logs'] as String) as List)
        ServiceLog.fromMap(Map.from(l as Map)),
    ],
  );
}

/// Starting intervals for a new vehicle: name, km, months.
const presets = <VehicleType, List<(String, int?, int?)>>{
  VehicleType.bike: [
    ('Engine oil change', 3000, 4),
    ('Oil filter', 6000, null),
    ('Chain clean and lube', 500, null),
    ('Chain and sprocket change', 20000, null),
    ('Air filter', 12000, 12),
    ('Spark plug', 10000, null),
    ('Brake pads check', 5000, 6),
    ('General service', 5000, 6),
  ],
  VehicleType.car: [
    ('Engine oil change', 10000, 12),
    ('Oil filter', 10000, 12),
    ('Tyre rotation', 10000, null),
    ('Air filter', 20000, 12),
    ('Brake fluid', null, 24),
    ('Coolant', 40000, 24),
    ('General service', 10000, 12),
  ],
  VehicleType.other: [('General service', 5000, 6)],
};
