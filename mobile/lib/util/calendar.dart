import '../api/models.dart';

/// Month/weekday names (Moroccan usage for Arabic). Weeks start on Monday.
const monthNames = <String, List<String>>{
  'ar': ['يناير', 'فبراير', 'مارس', 'أبريل', 'ماي', 'يونيو', 'يوليوز', 'غشت', 'شتنبر', 'أكتوبر', 'نونبر', 'دجنبر'],
  'fr': ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'],
  'en': ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
  'es': ['Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'],
};

const weekdayNames = <String, List<String>>{
  'ar': ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'],
  'fr': ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'],
  'en': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  'es': ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'],
};

String monthName(int month, String lang) => (monthNames[lang] ?? monthNames['ar']!)[month - 1];
String weekdayName(int weekday, String lang) => (weekdayNames[lang] ?? weekdayNames['ar']!)[weekday - 1];

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// 6 full weeks (Monday first) covering [month].
List<DateTime> monthGrid(DateTime month) {
  final first = DateTime(month.year, month.month);
  final start = first.subtract(Duration(days: first.weekday - 1));
  return [for (var i = 0; i < 42; i++) DateTime(start.year, start.month, start.day + i)];
}

/// Bookings grouped by local day, each day sorted by start time.
Map<DateTime, List<ProBooking>> byDay(Iterable<ProBooking> bookings) {
  final out = <DateTime, List<ProBooking>>{};
  for (final b in bookings) {
    (out[dayOf(b.startsAt)] ??= []).add(b);
  }
  for (final l in out.values) {
    l.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }
  return out;
}

/// Sum of non-cancelled bookings.
num revenue(Iterable<ProBooking> bookings) => bookings.where((b) => b.active).fold<num>(0, (sum, b) => sum + b.price);
