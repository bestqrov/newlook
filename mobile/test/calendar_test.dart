import 'package:flutter_test/flutter_test.dart';
import 'package:newlook/api/models.dart';
import 'package:newlook/util/calendar.dart';

ProBooking bk(String id, DateTime at, {String status = 'confirmed', num price = 50}) =>
    ProBooking(id: id, serviceName: 's', price: price, startsAt: at, clientName: 'c', clientPhone: '0612345678', status: status);

void main() {
  test('month grid: 42 days starting on Monday, covering the month', () {
    final g = monthGrid(DateTime(2026, 11));
    expect(g.length, 42);
    expect(g.first.weekday, DateTime.monday);
    expect(g.first, DateTime(2026, 10, 26));
    expect(g.contains(DateTime(2026, 11, 30)), isTrue);
  });

  test('bookings grouped by day, sorted, revenue ignores cancelled', () {
    final list = [
      bk('b', DateTime(2026, 11, 12, 15)),
      bk('a', DateTime(2026, 11, 12, 9)),
      bk('x', DateTime(2026, 11, 12, 11), status: 'cancelled', price: 999),
      bk('c', DateTime(2026, 11, 13, 10)),
    ];
    final days = byDay(list);
    expect(days[DateTime(2026, 11, 12)]!.map((b) => b.id), ['a', 'x', 'b']);
    expect(revenue(days[DateTime(2026, 11, 12)]!), 100);
    expect(monthName(11, 'ar'), 'نونبر');
    expect(weekdayName(1, 'fr'), 'Lun');
  });

  test('booking details parse items, end time and audience', () {
    final b = ProBooking.fromJson({
      'id': '1', 'serviceName': 'Fade + Barbe', 'price': 80, 'startsAt': '2026-11-12T10:00:00Z', 'endsAt': '2026-11-12T11:00:00Z',
      'clientName': 'Ali', 'clientPhone': '0612345678', 'status': 'pending', 'audience': 'men',
      'items': [{'name': 'Fade', 'price': 50, 'durationMinutes': 30}, {'name': 'Barbe', 'price': 30, 'durationMinutes': 30}],
    });
    expect(b.items.length, 2);
    expect(b.items.last.minutes, 30);
    expect(b.endsAt!.difference(b.startsAt).inMinutes, 60);
    expect(b.audience, 'men');
    expect(ProBooking.fromJson({'id': '1', 'serviceName': 's', 'price': 1, 'startsAt': '2026-11-12T10:00:00Z', 'clientName': 'a', 'clientPhone': 'p', 'status': 'done'}).items, isEmpty);
  });
}
