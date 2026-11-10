import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/models.dart';
import '../home/home_widgets.dart';
import '../home/visuals.dart';
import '../l10n/strings.dart';
import '../state/providers.dart';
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
  String? _category;
  bool _availableNow = false;
  late Future<List<Business>> _results = _load();
  late Future<List<Business>> _openNow = ref.read(repositoryProvider).search(availableNow: true);

  Future<List<Business>> _load() => ref.read(repositoryProvider).search(city: _city, category: _category, keyword: _keyword.text, availableNow: _availableNow);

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
    final cat = ref.read(catalogProvider).valueOrNull?.categories.where((c) => c.key == key).firstOrNull;
    if (cat == null) return;
    _category = cat.value;
    _reload();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _resultsKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
    });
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
      appBar: AppBar(title: Text(s.t('app.name'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)), actions: [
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
              onSelect: (c) { _category = _category == c.value ? null : c.value; _reload(); },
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
          TextField(controller: _keyword, textInputAction: TextInputAction.search, onSubmitted: (_) => _reload(), decoration: InputDecoration(hintText: s.t('home.search'), prefixIcon: const Icon(Icons.search))),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: DropdownButtonFormField<String?>(
              value: _city,
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12)),
              items: [DropdownMenuItem(value: null, child: Text(s.t('home.allCities'))), for (final c in cities) DropdownMenuItem(value: c, child: Text(cityLabel(c, s.lang)))],
              onChanged: (v) { _city = v; _reload(); },
            )),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChoiceChip(label: Text(s.t('home.availableNow')), selected: _availableNow, onSelected: (v) { _availableNow = v; _reload(); }),
            if (_category != null)
              InputChip(
                label: Text(catalog?.categoryOf(_category!).label(s.lang) ?? _category!),
                onDeleted: () { _category = null; _reload(); },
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
      child: SizedBox(height: 116, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(width: 104, child: Image.asset(categoryImage(b.categoryKey), fit: BoxFit.cover)),
        Expanded(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(cat?.label(s.lang) ?? b.category, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
          Text(b.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('📍 ${cityLabel(b.city, s.lang)}', style: const TextStyle(fontSize: 12)),
            LiveBadge(live: b.live),
          ]),
          if (b.price != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${b.service ?? ''} · ${s.t('home.from', {'p': formatPrice(b.price!)})}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
        ]))),
      ])),
    ));
  }
}
