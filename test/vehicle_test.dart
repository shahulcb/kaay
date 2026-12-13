import 'package:emi_reminder/reminders.dart';
import 'package:emi_reminder/vehicle.dart';
import 'package:flutter_test/flutter_test.dart';

final today = DateTime(2027, 1, 1);

ServiceItem item({
  String name = 'Engine oil change',
  int? everyKm = 3000,
  int? months,
  int lastKm = 12000,
  DateTime? lastDate,
  int id = 1,
}) => ServiceItem(
  id: id,
  name: name,
  everyKm: everyKm,
  everyMonths: months,
  lastKm: lastKm,
  lastDate: lastDate ?? today,
);

Vehicle bike({
  List<ServiceItem>? items,
  List<Reading>? readings,
  List<ServiceLog> logs = const [],
}) => Vehicle(
  id: 1,
  name: 'Splendor',
  dailyKm: 25,
  readings: readings ?? [Reading(today, 14000)],
  items: items ?? [item()],
  logs: logs,
);

List<Reminder> remind(Vehicle v, DateTime now, {int odometerDays = 0}) =>
    vehicleReminders(
      vehicles: [v],
      odometerDays: odometerDays,
      hour: 9,
      minute: 0,
      now: now,
    )..sort((a, b) => a.at.compareTo(b.at));

ServiceLog log(DateTime on, int km) =>
    ServiceLog(on: on, km: km, itemIds: [1], names: ['Engine oil change']);

void main() {
  test('estimates the due date from the distance left', () {
    // 1,000 km left at 25 km a day.
    final s = bike().status(item(), today);
    expect(s.dueKm, 15000);
    expect(s.kmLeft, 1000);
    expect(s.dueOn, DateTime(2027, 2, 10));
    // 300 km earlier is 28 days from now.
    expect(s.soonOn, DateTime(2027, 1, 29));
    expect(s.due, Due.ok);
  });

  test('whichever of distance and time comes first wins', () {
    final i = item(months: 1);
    expect(bike(items: [i]).status(i, today).dueOn, DateTime(2027, 2, 1));
  });

  test('short gaps have no early alert', () {
    final i = item(name: 'Chain lube', everyKm: 500, lastKm: 14000);
    expect(bike(items: [i]).status(i, today).soonOn, isNull);
  });

  test('daily distance comes from readings a week or more apart', () {
    final v = bike(
      readings: [Reading(today, 14000), Reading(DateTime(2027, 1, 11), 14400)],
    );
    expect(v.kmPerDay, 40);
    expect(
      bike(
        readings: [Reading(today, 14000), Reading(DateTime(2027, 1, 3), 14400)],
      ).kmPerDay,
      25,
    );
  });

  test('logging a service restarts the count, and deleting it undoes that', () {
    final over = bike(readings: [Reading(today, 15200)]);
    expect(over.status(item(), today).due, Due.now);
    final done = over.copy(logs: [log(today, 15200)]);
    expect(done.status(item(), today).dueKm, 18200);
    expect(done.status(item(), today).due, Due.ok);
    expect(done.copy(logs: []).status(item(), today).due, Due.now);
  });

  test('an older log does not move the count backwards', () {
    final v = bike(logs: [log(DateTime(2026, 6), 9000)]);
    expect(v.status(item(), today).dueKm, 15000);
    expect(v.latest!.km, 14000);
  });

  test('a lower reading corrects an earlier typing mistake', () {
    final v = bike(
      readings: [Reading(today, 14000), Reading(DateTime(2027, 1, 2), 140000)],
    ).withReading(Reading(DateTime(2027, 1, 5), 14100));
    expect(v.latest!.km, 14100);
    expect(v.readings.length, 2);
  });

  test('alerts early, on the due day, then weekly', () {
    final r = remind(bike(), today);
    expect(r.take(3).map((x) => x.at), [
      DateTime(2027, 1, 29, 9),
      DateTime(2027, 2, 10, 9),
      DateTime(2027, 2, 17, 9),
    ]);
    expect(r.first.title, 'Splendor: Engine oil change');
    expect(r.first.body, 'It is due soon, at 15,000 km. Log it once done.');
    expect(r.every((x) => x.vehicle), isTrue);
  });

  test('items due the same day share one notification', () {
    final r = remind(
      bike(
        items: [
          item(),
          item(name: 'Oil filter', id: 2),
        ],
      ),
      today,
    );
    expect(r.first.title, 'Splendor: 2 services due');
    expect(r.first.body, 'Engine oil change, Oil filter');
  });

  test('long overdue items keep their weekly rhythm', () {
    final i = item(everyKm: null, months: 1, lastDate: DateTime(2026, 1, 1));
    final r = remind(bike(items: [i]), DateTime(2027, 1, 1, 10));
    // Due 1 Feb 2026, a Sunday, so later Sundays.
    expect(r.first.at, DateTime(2027, 1, 3, 9));
    expect(r.length, serviceRepeats);
  });

  test('asks for the odometer at the chosen gap, or not at all', () {
    final v = bike(items: []);
    expect(remind(v, today, odometerDays: 14).map((x) => x.at.day), [
      15,
      29,
      12,
      26,
    ]);
    expect(remind(v, today), isEmpty);
  });

  test('survives a database round trip', () {
    final v = Vehicle.fromMap(bike(logs: [log(today, 14000)]).toMap());
    expect(v.items.single.name, 'Engine oil change');
    expect(v.logs.single.itemIds, [1]);
    expect(v.readings.single.km, 14000);
  });
}
