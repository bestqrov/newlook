import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:url_launcher/url_launcher.dart';

import '../api/client.dart';
import '../api/models.dart';
import '../l10n/strings.dart';
import '../state/providers.dart';
import '../theme/brand.dart';
import '../util/calendar.dart';
import '../util/format.dart';
import '../util/links.dart';
import '../widgets/async_view.dart';

const statusColors = <String, Color>{
  'pending': Color(0xFFF59E0B),
  'confirmed': Color(0xFF16A34A),
  'done': Color(0xFF64748B),
  'cancelled': Color(0xFFDC2626),
};

/// Month calendar of the pro's bookings + the selected day's full agenda.
class ProCalendarScreen extends ConsumerStatefulWidget {
  const ProCalendarScreen({super.key, required this.businessName, this.onUnauthorized, this.initialDay});
  final String businessName;
  final DateTime? initialDay;
  final VoidCallback? onUnauthorized;
  @override
  ConsumerState<ProCalendarScreen> createState() => _ProCalendarScreenState();
}

class _ProCalendarScreenState extends ConsumerState<ProCalendarScreen> {
  late DateTime _selected = dayOf(widget.initialDay ?? DateTime.now());
  late DateTime _month = DateTime(_selected.year, _selected.month);
  String? _filter;
  List<ProBooking>? _bookings;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await ref.read(repositoryProvider).myBookings();
      if (mounted) setState(() { _bookings = list; _error = null; });
    } on ApiException catch (e) {
      if (e.status == 401) {
        widget.onUnauthorized?.call();
        if (mounted) Navigator.of(context).pop();
        return;
      }
      if (mounted) setState(() => _error = e);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _setStatus(ProBooking b, String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(repositoryProvider).setBookingStatus(b.id, status);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.of(context).error(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _goMonth(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  void _goToday() {
    final now = DateTime.now();
    setState(() { _month = DateTime(now.year, now.month); _selected = dayOf(now); });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final list = _bookings;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: brandDark, foregroundColor: Colors.white,
        title: Text(s.t('cal.title')),
        actions: [TextButton(onPressed: _goToday, child: Text(s.t('cal.today'), style: const TextStyle(color: brandGold, fontWeight: FontWeight.bold)))],
      ),
      body: list == null
          ? Center(child: _error != null ? ErrorRetry(error: _error!, onRetry: _load) : const CircularProgressIndicator())
          : Builder(builder: (context) {
              final days = byDay(list);
              final monthItems = list.where((b) => b.startsAt.year == _month.year && b.startsAt.month == _month.month);
              final dayItems = (days[_selected] ?? const <ProBooking>[]).where((b) => _filter == null || b.status == _filter).toList();
              final allDay = days[_selected] ?? const <ProBooking>[];
              return RefreshIndicator(
                onRefresh: _load,
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
                  // ── Month header + month totals
                  Container(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
                    decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(22)),
                    child: Column(children: [
                      Row(children: [
                        IconButton(onPressed: () => _goMonth(-1), icon: const Icon(Icons.chevron_left), color: Colors.white),
                        Expanded(child: Text('${monthName(_month.month, s.lang)} ${_month.year}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold))),
                        IconButton(onPressed: () => _goMonth(1), icon: const Icon(Icons.chevron_right), color: Colors.white),
                      ]),
                      Row(children: [
                        _Stat(value: '${monthItems.where((b) => b.active).length}', label: s.t('cal.month')),
                        _Stat(value: '${formatPrice(revenue(monthItems))} ${s.t('common.mad')}', label: s.t('cal.revenue')),
                      ]),
                      const SizedBox(height: 10),
                      _MonthGrid(month: _month, selected: _selected, days: days, lang: s.lang, onSelect: (d) => setState(() {
                        _selected = d;
                        if (d.month != _month.month) _month = DateTime(d.year, d.month);
                      })),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  // ── Selected day summary
                  Row(children: [
                    Expanded(child: Text('${weekdayName(_selected.weekday, s.lang)} ${_selected.day} ${monthName(_selected.month, s.lang)}', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
                    Text(s.t('cal.count', {'n': allDay.where((b) => b.active).length})),
                  ]),
                  if (allDay.isNotEmpty)
                    Text('${s.t('cal.revenue')}: ${formatPrice(revenue(allDay))} ${s.t('common.mad')}', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 8),
                  SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                    for (final f in [null, 'pending', 'confirmed', 'done', 'cancelled'])
                      Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoiceChip(
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                        avatar: f == null ? null : CircleAvatar(radius: 5, backgroundColor: statusColors[f]),
                        label: Text('${f == null ? s.t('cal.all') : s.t('bstatus.$f')} (${f == null ? allDay.length : allDay.where((b) => b.status == f).length})'),
                      )),
                  ])),
                  const SizedBox(height: 8),
                  if (dayItems.isEmpty)
                    Padding(padding: const EdgeInsets.all(28), child: Column(children: [
                      Icon(Icons.event_available, size: 48, color: theme.colorScheme.outline),
                      const SizedBox(height: 8),
                      Text(s.t('cal.dayEmpty'), textAlign: TextAlign.center),
                    ])),
                  for (final b in dayItems)
                    _BookingCard(b: b, busy: _busy, businessName: widget.businessName, onStatus: (st) => _setStatus(b, st)),
                ]),
              );
            }),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Expanded(child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          FittedBox(child: Text(value, style: const TextStyle(color: brandGold, fontSize: 20, fontWeight: FontWeight.bold))),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ));
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.selected, required this.days, required this.lang, required this.onSelect});
  final DateTime month, selected;
  final Map<DateTime, List<ProBooking>> days;
  final String lang;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final today = dayOf(DateTime.now());
    return Column(children: [
      Row(children: [
        for (var w = 1; w <= 7; w++)
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(weekdayName(w, lang), style: const TextStyle(color: Colors.white60, fontSize: 11)))),
      ]),
      const SizedBox(height: 6),
      GridView.count(
        crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4, crossAxisSpacing: 4, childAspectRatio: 0.85,
        children: [
          for (final d in monthGrid(month))
            _DayCell(
              day: d,
              inMonth: d.month == month.month,
              isToday: d == today,
              isSelected: d == selected,
              bookings: days[d] ?? const [],
              onTap: () => onSelect(d),
            ),
        ],
      ),
    ]);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.inMonth, required this.isToday, required this.isSelected, required this.bookings, required this.onTap});
  final DateTime day;
  final bool inMonth, isToday, isSelected;
  final List<ProBooking> bookings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = bookings.where((b) => b.active).toList();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: isSelected ? brandGold : (active.isNotEmpty ? Colors.white.withOpacity(0.08) : Colors.transparent),
          borderRadius: BorderRadius.circular(12),
          border: isToday && !isSelected ? Border.all(color: brandGold, width: 1.5) : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${day.day}', style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isSelected ? brandDark : (inMonth ? Colors.white : Colors.white30),
          )),
          const SizedBox(height: 3),
          SizedBox(height: 8, child: active.length > 3
              ? Text('${active.length}', style: TextStyle(fontSize: 8, height: 1, fontWeight: FontWeight.bold, color: isSelected ? brandDark : brandGold))
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final b in active)
                    Container(width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(shape: BoxShape.circle, color: statusColors[b.status])),
                ])),
        ]),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.b, required this.busy, required this.businessName, required this.onStatus});
  final ProBooking b;
  final bool busy;
  final String businessName;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final hm = DateFormat('HH:mm', 'en');
    final color = statusColors[b.status] ?? Colors.grey;
    final wa = whatsappUri(b.clientPhone, s.t('cal.waText', {'name': b.clientName, 'biz': businessName, 'date': '${DateFormat('dd/MM', 'en').format(b.startsAt)} ${hm.format(b.startsAt)}'}));
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(width: 6, color: color),
        Expanded(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.schedule, size: 18),
            const SizedBox(width: 4),
            Text(b.endsAt == null ? hm.format(b.startsAt) : '${hm.format(b.startsAt)} – ${hm.format(b.endsAt!)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(20)),
              child: Text(s.t('bstatus.${b.status}'), style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.person_outline, size: 18),
            const SizedBox(width: 4),
            Expanded(child: Text(b.clientName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            if (b.audience != null) Text(s.t('aud.${b.audience}'), style: const TextStyle(fontSize: 12)),
          ]),
          Text(b.clientPhone, textDirection: TextDirection.ltr, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          const Divider(height: 16),
          if (b.items.length > 1)
            for (final i in b.items)
              Padding(padding: const EdgeInsets.only(bottom: 2), child: Row(children: [
                const Text('•  '),
                Expanded(child: Text(i.minutes > 0 ? '${i.name} · ${i.minutes} ${s.t('common.min')}' : i.name)),
                Text('${formatPrice(i.price)} ${s.t('common.mad')}'),
              ]))
          else
            Text(b.serviceName),
          const SizedBox(height: 4),
          Row(children: [
            if (b.createdAt != null) Expanded(child: Text(s.t('cal.bookedAt', {'d': DateFormat('dd/MM HH:mm', 'en').format(b.createdAt!)}), style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant))) else const Spacer(),
            Text('${formatPrice(b.price)} ${s.t('common.mad')}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            OutlinedButton.icon(onPressed: () => launchUrl(Uri(scheme: 'tel', path: b.clientPhone)), icon: const Icon(Icons.call, size: 18), label: Text(s.t('cal.call'))),
            if (wa != null)
              OutlinedButton.icon(
                onPressed: () => launchUrl(wa, mode: LaunchMode.externalApplication),
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF128C7E)),
                icon: const Icon(Icons.chat, size: 18), label: Text(s.t('cal.whatsapp')),
              ),
            if (b.status == 'pending') FilledButton(onPressed: busy ? null : () => onStatus('confirmed'), style: FilledButton.styleFrom(backgroundColor: statusColors['confirmed']), child: Text(s.t('pro.confirm'))),
            if (b.status == 'confirmed') FilledButton(onPressed: busy ? null : () => onStatus('done'), child: Text(s.t('pro.done'))),
            if (b.status == 'pending' || b.status == 'confirmed') TextButton(onPressed: busy ? null : () => onStatus('cancelled'), style: TextButton.styleFrom(foregroundColor: statusColors['cancelled']), child: Text(s.t('pro.cancel'))),
          ]),
        ]))),
      ])),
    );
  }
}
