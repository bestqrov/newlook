import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/client.dart';
import '../api/models.dart';
import '../config.dart';
import '../l10n/strings.dart';
import '../state/providers.dart';
import '../util/format.dart';
import '../theme/brand.dart';
import '../widgets/live_badge.dart';
import '../home/visuals.dart';
import '../push/push_service.dart';
import 'pro_calendar_screen.dart';
import 'pro_edit_screen.dart';
import 'pro_welcome.dart';

/// Login form, or the pro dashboard when a session exists.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key, this.openDay});
  /// YYYY-MM-DD from a booking notification: open the calendar on that day.
  final String? openDay;
  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  bool _loading = true;
  ProBusiness? _business;
  bool _signedIn = false;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final repo = ref.read(repositoryProvider);
    try {
      _signedIn = await repo.signedIn();
      _business = _signedIn ? await repo.myBusiness() : null;
    } catch (_) {
      _signedIn = false;
    }
    if (mounted) setState(() => _loading = false);
    if (_business != null) _registerPush();
  }

  /// This phone receives the pro's booking / queue notifications (unless turned off).
  Future<void> _registerPush() async {
    final push = PushService.instance;
    final prefs = ref.read(prefsProvider);
    if (!push.enabled || prefs.getBool(PushService.proOffKey) == true) return;
    await push.askPermission();
    final token = push.token;
    if (token == null) return;
    try {
      await ref.read(repositoryProvider).registerDevice(token, pushLang(prefs));
      await prefs.setBool(PushService.proKey, true);
    } catch (_) {/* retried next time */}
  }

  /// After login / sign-up: errors propagate to the form that called it.
  Future<void> _afterAuth() async {
    final biz = await ref.read(repositoryProvider).myBusiness();
    if (mounted) setState(() { _signedIn = true; _business = biz; });
    if (biz != null) _registerPush();
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    _loggingOut = true;
    try {
      // Stop notifications for this account on this phone first (needs the session).
      final token = PushService.instance.token;
      await ref.read(prefsProvider).setBool(PushService.proKey, false);
      if (token != null) {
        try {
          await ref.read(repositoryProvider).unregisterDevice(token);
        } catch (_) {/* the server forgets dead tokens anyway */}
      }
      try {
        await ref.read(repositoryProvider).logout();
      } catch (_) {/* log out locally anyway */}
      if (mounted) setState(() { _signedIn = false; _business = null; });
    } finally {
      _loggingOut = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: brandDark, body: Center(child: CircularProgressIndicator(color: brandGold)));
    if (_signedIn && _business != null) return _ProDashboard(business: _business!, onLogout: _logout, openDay: widget.openDay, onPushChanged: _registerPush);
    return ProWelcome(key: ValueKey(_signedIn), signedIn: _signedIn, onReady: _afterAuth, onLogout: _logout);
  }
}

class _ProDashboard extends ConsumerStatefulWidget {
  const _ProDashboard({required this.business, required this.onLogout, this.openDay, required this.onPushChanged});
  final ProBusiness business;
  final Future<void> Function() onLogout;
  final String? openDay;
  final Future<void> Function() onPushChanged;
  @override
  ConsumerState<_ProDashboard> createState() => _ProDashboardState();
}

class _ProDashboardState extends ConsumerState<_ProDashboard> {
  late Live? _live = widget.business.live;
  late bool _published = widget.business.published;
  late String _name = widget.business.name;
  List<QueueEntry> _queue = const [];
  List<ProBooking> _bookings = const [];
  String _msg = '';
  bool _busy = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _refresh());
    final day = DateTime.tryParse(widget.openDay ?? '');
    if (day != null) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _openCalendar(day); });
  }

  late bool _pushOff = ref.read(prefsProvider).getBool(PushService.proOffKey) ?? false;

  Future<void> _togglePush() async {
    final prefs = ref.read(prefsProvider);
    final off = !_pushOff;
    setState(() => _pushOff = off);
    await prefs.setBool(PushService.proOffKey, off);
    final token = PushService.instance.token;
    if (off) {
      if (token != null) {
        try {
          await ref.read(repositoryProvider).unregisterDevice(token);
        } catch (_) {}
      }
    } else {
      await widget.onPushChanged();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.of(context).t(off ? 'push.offDone' : 'push.onDone'))));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _hasQueue => ref.read(catalogProvider).valueOrNull?.categoryOf(widget.business.category).has('walkin_queue') ?? false;

  Future<void> _logout() async {
    _timer?.cancel();
    await widget.onLogout();
  }

  Future<void> _refresh() async {
    final repo = ref.read(repositoryProvider);
    try {
      await ref.read(catalogProvider.future);
    } catch (_) {/* catalog failure tolerated */}
    if (!mounted) return;
    try {
      final biz = await repo.myBusiness();
      if (!mounted) return;
      if (biz != null) setState(() { _live = biz.live; _published = biz.published; _name = biz.name; });
    } on ApiException catch (e) {
      if (e.status == 401) {
        _logout();
        return;
      }
    } catch (_) {/* keep last status */}
    if (!mounted) return;
    try {
      final bookings = await repo.myBookings();
      if (!mounted) return;
      setState(() {
        final cutoff = DateTime.now().subtract(const Duration(hours: 12));
        _bookings = bookings.where((b) => b.startsAt.isAfter(cutoff) && (b.status == 'pending' || b.status == 'confirmed')).toList();
      });
    } on ApiException catch (e) {
      if (e.status == 401) {
        _logout();
        return;
      }
    } catch (_) {/* keep last data; retry next tick */}
    if (!mounted || !_hasQueue) return;
    try {
      final queue = await repo.myQueue();
      if (!mounted) return;
      setState(() => _queue = queue);
    } on ApiException catch (e) {
      if (e.status == 401) _logout();
    } catch (_) {/* keep last data; retry next tick */}
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) setState(() => _msg = '');
    } on ApiException catch (e) {
      if (e.status == 401) {
        _logout();
        return;
      }
      if (mounted) setState(() => _msg = S.of(context).error(e));
    } catch (e) {
      if (mounted) setState(() => _msg = S.of(context).error(e));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _refresh();
  }

  Future<void> _openCalendar([DateTime? day]) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProCalendarScreen(businessName: _name, onUnauthorized: _logout, initialDay: day)));
    if (mounted) await _refresh();
  }

  Future<void> _openEditor() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProEditScreen()));
    if (mounted) await _refresh();
  }

  Future<void> _setLive(String state) => _run(() async {
        final l = await ref.read(repositoryProvider).setLive(state);
        if (mounted) setState(() => _live = l);
      });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final repo = ref.read(repositoryProvider);
    final cat = ref.watch(catalogProvider).valueOrNull?.categoryOf(widget.business.category);
    final states = cat?.liveStates ?? const <String>[];
    final time = DateFormat('dd/MM HH:mm', 'en');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: brandDark, foregroundColor: Colors.white,
        title: Text(s.t('pro.title')),
        actions: [
          if (PushService.instance.enabled)
            IconButton(onPressed: _togglePush, icon: Icon(_pushOff ? Icons.notifications_off_outlined : Icons.notifications_active_outlined), tooltip: s.t(_pushOff ? 'push.turnOn' : 'push.turnOff')),
          IconButton(onPressed: _openCalendar, icon: const Icon(Icons.calendar_month), tooltip: s.t('cal.title')),
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout), tooltip: s.t('pro.logout')),
        ],
      ),
      body: RefreshIndicator(onRefresh: _refresh, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
        _Header(
          name: _name,
          category: cat?.label(s.lang) ?? widget.business.category,
          image: categoryImage(cat?.key ?? ''),
          live: _live,
          stats: [
            (s.t('pro.statBookings'), _bookings.length),
            if (_hasQueue) (s.t('pro.statQueue'), _queue.length),
          ],
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(
            onPressed: _openCalendar,
            style: FilledButton.styleFrom(backgroundColor: brandGold, foregroundColor: brandDark, minimumSize: const Size.fromHeight(52), textStyle: const TextStyle(fontWeight: FontWeight.bold)),
            icon: const Icon(Icons.calendar_month), label: Text(s.t('cal.title')),
          )),
          const SizedBox(width: 8),
          IconButton.filledTonal(onPressed: _openEditor, icon: const Icon(Icons.edit_outlined), tooltip: s.t('pro.editProfile')),
        ]),
        const SizedBox(height: 12),
        if (!_published) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: brandGold.withOpacity(0.18), borderRadius: BorderRadius.circular(16), border: Border.all(color: brandGold)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.visibility_off_outlined),
                const SizedBox(width: 8),
                Expanded(child: Text(s.t('pro.unpublished'))),
              ]),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: brandPurple, foregroundColor: Colors.white),
                onPressed: _openEditor,
                icon: const Icon(Icons.edit_outlined), label: Text(s.t('pro.editProfile')),
              ),
            ]),
          ),
          const SizedBox(height: 16),
        ],
        if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_msg, style: TextStyle(color: theme.colorScheme.error))),
        if (states.isNotEmpty) ...[
          Row(children: [Expanded(child: Text(s.t('pro.status'), style: theme.textTheme.titleLarge)), LiveBadge(live: _live)]),
          const SizedBox(height: 8),
          GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 2.6, mainAxisSpacing: 8, crossAxisSpacing: 8, children: [
            for (final st in states)
              _live?.state == st
                  ? FilledButton(onPressed: _busy ? null : () => _setLive(st), child: Text(s.t('state.$st'), style: const TextStyle(fontSize: 18)))
                  : OutlinedButton(onPressed: _busy ? null : () => _setLive(st), child: Text(s.t('state.$st'), style: const TextStyle(fontSize: 18))),
          ]),
          const SizedBox(height: 24),
        ],
        if (_hasQueue) ...[
          Text(s.t('pro.queue', {'n': _queue.length}), style: theme.textTheme.titleLarge),
          if (_queue.isEmpty) Text(s.t('pro.queueEmpty')),
          for (final (i, e) in _queue.indexed)
            Card(child: ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(e.name),
              subtitle: Text('${e.phone} · ${DateFormat.Hm('en').format(e.createdAt)}'),
              trailing: Wrap(spacing: 4, children: [
                FilledButton(onPressed: _busy ? null : () => _run(() => repo.serve(e.id)), child: Text(s.t('pro.served'))),
                OutlinedButton(onPressed: _busy ? null : () => _run(() => repo.noShow(e.id)), child: Text(s.t('pro.noShow'))),
              ]),
            )),
          const SizedBox(height: 24),
        ],
        Text(s.t('pro.bookings'), style: theme.textTheme.titleLarge),
        if (_bookings.isEmpty) Text(s.t('pro.noBookings')),
        for (final b in _bookings)
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(b.clientName, style: const TextStyle(fontWeight: FontWeight.bold))), Text(s.t('bstatus.${b.status}'))]),
            Text('${b.serviceName} · ${formatPrice(b.price)} ${s.t('common.mad')} · ${time.format(b.startsAt)}'),
            InkWell(onTap: () => launchUrl(Uri(scheme: 'tel', path: b.clientPhone)), child: Text(b.clientPhone, style: TextStyle(color: theme.colorScheme.primary))),
            Wrap(spacing: 8, children: [
              if (b.status == 'pending') FilledButton(onPressed: _busy ? null : () => _run(() => repo.setBookingStatus(b.id, 'confirmed')), child: Text(s.t('pro.confirm'))),
              if (b.status == 'confirmed') OutlinedButton(onPressed: _busy ? null : () => _run(() => repo.setBookingStatus(b.id, 'done')), child: Text(s.t('pro.done'))),
              TextButton(onPressed: _busy ? null : () => _run(() => repo.setBookingStatus(b.id, 'cancelled')), child: Text(s.t('pro.cancel'))),
            ]),
          ]))),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _openEditor,
          style: FilledButton.styleFrom(backgroundColor: brandPurple, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.edit_outlined), label: Text(s.t('pro.editProfile')),
        ),
        TextButton.icon(onPressed: () => launchUrl(Uri.parse('$apiBase/pro'), mode: LaunchMode.externalApplication), icon: const Icon(Icons.photo_library_outlined), label: Text(s.t('pro.photosOnSite'))),
      ])),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.category, required this.image, required this.live, required this.stats});
  final String name, category, image;
  final Live? live;
  final List<(String, int)> stats;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(shape: BoxShape.circle, color: brandGold),
              child: CircleAvatar(radius: 28, backgroundImage: AssetImage(image)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              Text(category, style: const TextStyle(color: brandGoldLight)),
            ])),
            LiveBadge(live: live),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            for (final (i, (label, n)) in stats.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(14)),
                child: Column(children: [
                  Text('$n', style: const TextStyle(color: brandGold, fontSize: 24, fontWeight: FontWeight.bold)),
                  Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              )),
            ],
          ]),
        ]),
      );
}
