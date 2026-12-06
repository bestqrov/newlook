import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/models.dart';
import '../home/home_widgets.dart';
import '../home/suggestions.dart';
import '../l10n/strings.dart';
import '../state/providers.dart';
import '../theme/brand.dart';
import '../util/format.dart';
import '../values.dart';
import '../widgets/async_view.dart';
import '../widgets/live_badge.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _keyword = TextEditingController();
  final _resultsKey = GlobalKey();
  String? _city;
  String? _district;
  List<String> _districts = const [];
  num? _minPrice, _maxPrice;
  String? _category;
  bool _availableNow = false;
  bool _homeService = false;
  /// Arabic keyword from a quick-pick chip (used when nothing is typed).
  String? _chip;
  late Future<List<Business>> _results = _load();
  late Future<List<Business>> _openNow = ref.read(repositoryProvider).search(availableNow: true);

  Future<List<Business>> _load() => ref.read(repositoryProvider).search(
        city: _city, district: _district, category: _category, minPrice: _minPrice, maxPrice: _maxPrice,
        availableNow: _availableNow, homeService: _homeService,
        keyword: _keyword.text.trim().isNotEmpty ? _keyword.text : (_chip ?? ''),
      );

  Future<void> _pickLanguage() async {
    final s = S.of(context);
    final current = ref.read(languageProvider);
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(s.t('lang.title'), style: const TextStyle(fontWeight: FontWeight.bold))),
        ListTile(leading: const Icon(Icons.phone_android), title: Text(s.t('lang.device')), trailing: current == null ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(context, '')),
        for (final e in languageNames.entries)
          ListTile(title: Text(e.value), trailing: current == e.key ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(context, e.key)),
      ])),
    );
    if (picked != null) await ref.read(languageProvider.notifier).set(picked.isEmpty ? null : picked);
  }

  Future<void> _reload() async {
    if (ref.read(catalogProvider).hasError) ref.invalidate(catalogProvider);
    final f = _load();
    setState(() {
      _results = f;
      _openNow = ref.read(repositoryProvider).search(availableNow: true);
    });
    await f.catchError((_) => <Business>[]);
  }

  /// Hero, men/women doors, inspiration: filter by category and jump to the results.
  void _openCategory(String key) {
    _chip = null;
    final cat = ref.read(catalogProvider).valueOrNull?.categories.where((c) => c.key == key).firstOrNull;
    if (cat == null) return;
    _category = cat.value;
    _reload();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _resultsKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
    });
  }

  /// City changed: reset the district and load the districts of that city.
  Future<void> _setCity(String? city) async {
    _city = city;
    _district = null;
    setState(() => _districts = const []);
    _reload();
    if (city == null) return;
    try {
      final list = await ref.read(repositoryProvider).districts(city);
      if (mounted && _city == city) setState(() => _districts = list);
    } catch (_) {/* the district filter just stays hidden */}
  }

  Future<void> _pickPrice() async {
    final s = S.of(context);
    final min = TextEditingController(text: _minPrice?.toString() ?? '');
    final max = TextEditingController(text: _maxPrice?.toString() ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(s.t('home.price')),
      content: Row(children: [
        Expanded(child: TextField(controller: min, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('home.priceMin'), suffixText: s.t('common.mad')))),
        const SizedBox(width: 12),
        Expanded(child: TextField(controller: max, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('home.priceMax'), suffixText: s.t('common.mad')))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('home.priceClear'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('home.priceApply'))),
      ],
    ));
    if (ok == null) return;
    num? parse(TextEditingController c) { final v = num.tryParse(c.text.trim()); return v != null && v > 0 ? v : null; }
    _minPrice = ok ? parse(min) : null;
    _maxPrice = ok ? parse(max) : null;
    _reload();
  }

  String _priceLabel(S s) {
    if (_minPrice == null && _maxPrice == null) return s.t('home.price');
    final a = _minPrice == null ? '' : formatPrice(_minPrice!), b = _maxPrice == null ? '' : formatPrice(_maxPrice!);
    if (_maxPrice == null) return s.t('home.priceFrom', {'p': a});
    if (_minPrice == null) return s.t('home.priceUpTo', {'p': b});
    return s.t('home.priceRange', {'a': a, 'b': b});
  }

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final catalog = ref.watch(catalogProvider).valueOrNull;
    final ticket = ref.watch(ticketProvider);
    final hour = DateTime.now().hour;
    final greeting = s.t(hour < 12 ? 'greet.morning' : hour < 18 ? 'greet.afternoon' : 'greet.evening');

    return Scaffold(
      appBar: AppBar(title: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 36, height: 36, padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(gradient: brandGradient, shape: BoxShape.circle),
          child: Image.asset(logoAsset),
        ),
        const SizedBox(width: 8),
        Text(s.t('app.name'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      ]), actions: [
        IconButton(onPressed: _pickLanguage, icon: const Icon(Icons.translate), tooltip: s.t('lang.title')),
        TextButton.icon(onPressed: () => context.push('/pro'), icon: const Icon(Icons.storefront), label: Text(s.t('home.pro'))),
      ]),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
          Text(greeting, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          Text(s.t('home.tagline'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          if (ticket != null) ...[
            Card(child: ListTile(leading: const Icon(Icons.confirmation_number), title: Text(s.t('home.ticket', {'name': ticket.businessName})), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/ticket'))),
            const SizedBox(height: 14),
          ],
          HomeHero(onOpen: _openCategory),
          const SizedBox(height: 16),
          GenderDoors(onOpen: _openCategory),

          if (catalog != null) ...[
            SectionTitle(s.t('home.categories')),
            CategoryTiles(
              categories: catalog.categories,
              selected: _category,
              onSelect: (c) { _chip = null; _category = _category == c.value ? null : c.value; _reload(); },
            ),
          ],

          FutureBuilder<List<Business>>(
            future: _openNow,
            builder: (context, snap) {
              final list = snap.data ?? const <Business>[];
              if (snap.connectionState == ConnectionState.done && list.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SectionTitle('🟢 ${s.t('home.availableNow')}'),
                SizedBox(height: 190, child: snap.connectionState != ConnectionState.done
                    ? Row(children: const [Skeleton(height: 180, width: 170), SizedBox(width: 10), Skeleton(height: 180, width: 170)])
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => AvailableCard(b: list[i], onTap: () => context.push('/b/${list[i].id}')),
                      )),
              ]);
            },
          ),

          SectionTitle('✨ ${s.t('home.inspiration')}'),
          InspirationStrip(onOpen: _openCategory),

          SectionTitle(s.t('home.find')),
          TextField(
            controller: _keyword,
            textInputAction: TextInputAction.search,
            onChanged: (v) { if (v.isNotEmpty && _chip != null) setState(() => _chip = null); },
            onSubmitted: (_) => _reload(),
            decoration: InputDecoration(hintText: s.t('home.search'), prefixIcon: const Icon(Icons.search)),
          ),
          const SizedBox(height: 8),
          // Search without typing: services for the selected specialty (or popular ones).
          Text(s.t('home.quick'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (label, keyword) in suggestionsFor(_category == null ? null : catalog?.categoryOf(_category!).key))
              ChoiceChip(
                label: Text(s.t(label)),
                selected: _chip == keyword,
                onSelected: (_) {
                  _keyword.clear();
                  setState(() => _chip = _chip == keyword ? null : keyword);
                  _reload();
                },
              ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: DropdownButtonFormField<String?>(
              value: _city,
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12)),
              items: [DropdownMenuItem(value: null, child: Text(s.t('home.allCities'))), for (final c in cities) DropdownMenuItem(value: c, child: Text(cityLabel(c, s.lang)))],
              onChanged: _setCity,
            )),
            if (_districts.isNotEmpty) ...[
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String?>(
                value: _district,
                isExpanded: true,
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12)),
                items: [DropdownMenuItem(value: null, child: Text(s.t('home.allDistricts'))), for (final d in _districts) DropdownMenuItem(value: d, child: Text(d, overflow: TextOverflow.ellipsis))],
                onChanged: (v) { _district = v; _reload(); },
              )),
            ],
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChoiceChip(label: Text(s.t('home.availableNow')), selected: _availableNow, onSelected: (v) { _availableNow = v; _reload(); }),
            ChoiceChip(avatar: const Icon(Icons.payments_outlined, size: 18), label: Text(_priceLabel(s)), selected: _minPrice != null || _maxPrice != null, onSelected: (_) => _pickPrice()),
            ChoiceChip(avatar: const Icon(Icons.home_outlined, size: 18), label: Text(s.t('home.homeService')), selected: _homeService, onSelected: (v) { _homeService = v; _reload(); }),
            if (_category != null)
              InputChip(
                label: Text(catalog?.categoryOf(_category!).label(s.lang) ?? _category!),
                onDeleted: () { _chip = null; _category = null; _reload(); },
              ),
          ]),
          const SizedBox(height: 12),
          FutureBuilder<List<Business>>(
            key: _resultsKey,
            future: _results,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return Column(children: const [Skeleton(), SizedBox(height: 10), Skeleton(), SizedBox(height: 10), Skeleton()]);
              }
              if (snap.hasError) return ErrorRetry(error: snap.error!, onRetry: _reload);
              final list = snap.data!;
              if (list.isEmpty) return Padding(padding: const EdgeInsets.all(32), child: Text(s.t('home.empty'), textAlign: TextAlign.center));
              return Column(children: [for (final b in list) Padding(padding: const EdgeInsets.only(bottom: 10), child: _BusinessCard(b: b, catalog: catalog))]);
            },
          ),
        ]),
      ),
    );
  }
}

class _BusinessCard extends StatelessWidget {
  const _BusinessCard({required this.b, required this.catalog});
  final Business b;
  final Catalog? catalog;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final cat = catalog?.categoryOf(b.category);
    final color = cat?.theme.colors.primary ?? Theme.of(context).colorScheme.primary;
    return Card(clipBehavior: Clip.antiAlias, child: InkWell(
      onTap: () => context.push('/b/${b.id}'),
      // Grows when the city/live/slots line wraps, instead of overflowing.
      child: IntrinsicHeight(child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 116), child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(width: 104, child: BusinessPhoto(b: b)),
        Expanded(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(cat?.label(s.lang) ?? b.category, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
          Text(b.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('📍 ${cityLabel(b.city, s.lang)}${b.address.district.isEmpty ? '' : ' · ${b.address.district}'}', style: const TextStyle(fontSize: 12)),
            LiveBadge(live: b.live),
            if ((b.slotsToday ?? 0) > 0)
              Text(b.slotsToday == 1 ? s.t('home.slotLeft') : s.t('home.slotsLeft', {'n': b.slotsToday}), style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
          ]),
          if (b.price != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${b.service ?? ''} · ${s.t('home.from', {'p': formatPrice(b.price!)})}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
        ]))),
      ]))),
    ));
  }
}
