import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../api/models.dart';
import '../config.dart';
import '../l10n/strings.dart';
import '../values.dart';
import '../widgets/live_badge.dart';
import 'visuals.dart';

const _shade = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)]);

/// Photo with a dark gradient and a title at the bottom.
class PhotoCard extends StatelessWidget {
  const PhotoCard({super.key, required this.image, required this.title, this.subtitle, this.onTap, this.radius = 18, this.titleStyle});
  final String image, title;
  final String? subtitle;
  final VoidCallback? onTap;
  final double radius;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Material(child: InkWell(onTap: onTap, child: Stack(fit: StackFit.expand, children: [
        Image.asset(image, fit: BoxFit.cover),
        const DecoratedBox(decoration: BoxDecoration(gradient: _shade)),
        PositionedDirectional(start: 14, end: 14, bottom: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: titleStyle ?? theme.textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
          if (subtitle != null) Text(subtitle!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ])),
      ]))),
    );
  }
}

/// Auto-playing hero carousel (one slide every 4 s) with page dots.
class HomeHero extends StatefulWidget {
  const HomeHero({super.key, required this.onOpen});
  final ValueChanged<String> onOpen; // category key
  @override
  State<HomeHero> createState() => _HomeHeroState();
}

class _HomeHeroState extends State<HomeHero> {
  final _page = PageController(viewportFraction: 0.92);
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_page.hasClients) return;
      _page.animateToPage((_index + 1) % heroSlides.length, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Column(children: [
      SizedBox(height: 210, child: PageView.builder(
        controller: _page,
        itemCount: heroSlides.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) {
          final slide = heroSlides[i];
          return Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: PhotoCard(
            image: slide.image,
            title: s.t(slide.titleKey),
            subtitle: s.t('hero.cta'),
            radius: 22,
            titleStyle: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
            onTap: () => widget.onOpen(slide.categoryKey),
          ));
        },
      )),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < heroSlides.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _index ? 18 : 6, height: 6,
            decoration: BoxDecoration(color: i == _index ? theme.colorScheme.primary : theme.colorScheme.outline, borderRadius: BorderRadius.circular(3)),
          ),
      ]),
    ]);
  }
}

/// Two big doors: men (barber) and women (salon).
class GenderDoors extends StatelessWidget {
  const GenderDoors({super.key, required this.onOpen});
  final ValueChanged<String> onOpen;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SizedBox(height: 150, child: Row(children: [
      Expanded(child: PhotoCard(image: menImage, title: s.t('home.men'), subtitle: s.t('home.menSub'), onTap: () => onOpen('barber'))),
      const SizedBox(width: 10),
      Expanded(child: PhotoCard(image: womenImage, title: s.t('home.women'), subtitle: s.t('home.womenSub'), onTap: () => onOpen('women_salon'))),
    ]));
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      );
}

/// Category tiles with photos (horizontal).
class CategoryTiles extends StatelessWidget {
  const CategoryTiles({super.key, required this.categories, required this.selected, required this.onSelect});
  final List<CategoryDef> categories;
  final String? selected; // category value
  final ValueChanged<CategoryDef> onSelect;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(height: 112, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: categories.length,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (_, i) {
        final c = categories[i];
        final on = c.value == selected;
        return SizedBox(width: 96, child: Column(children: [
          GestureDetector(
            onTap: () => onSelect(c),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? primary : Colors.transparent, width: 3)),
              child: CircleAvatar(radius: 34, backgroundImage: AssetImage(categoryImage(c.key))),
            ),
          ),
          const SizedBox(height: 4),
          Text(c.label(s.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.bold : FontWeight.normal)),
        ]));
      },
    ));
  }
}

/// "Inspiration": styles as tall photos (opens the matching category).
class InspirationStrip extends StatelessWidget {
  const InspirationStrip({super.key, required this.onOpen});
  final ValueChanged<String> onOpen;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SizedBox(height: 190, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: inspiration.length,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (_, i) {
        final (image, key, cat) = inspiration[i];
        return SizedBox(width: 130, child: PhotoCard(image: image, title: s.t(key), radius: 16, titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), onTap: () => onOpen(cat)));
      },
    ));
  }
}

/// Small card for the "available now" strip.
class AvailableCard extends StatelessWidget {
  const AvailableCard({super.key, required this.b, required this.onTap});
  final Business b;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SizedBox(width: 170, child: Card(clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(height: 90, width: double.infinity, child: BusinessPhoto(b: b)),
      Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text('📍 ${cityLabel(b.city, s.lang)}', maxLines: 1, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        LiveBadge(live: b.live),
      ])),
    ]))));
  }
}

/// Pulsing grey placeholder while content loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 96, this.width = double.infinity, this.radius = 14});
  final double height, width, radius;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.outlineVariant;
    return FadeTransition(
      opacity: Tween(begin: 0.35, end: 0.8).animate(_c),
      child: Container(height: widget.height, width: widget.width, decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(widget.radius))),
    );
  }
}

/// The pro's own photo (latest portfolio work); the category artwork while loading or if none.
class BusinessPhoto extends StatelessWidget {
  const BusinessPhoto({super.key, required this.b});
  final Business b;
  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(categoryImage(b.categoryKey), fit: BoxFit.cover);
    final cover = b.cover;
    if (cover == null || cover.isEmpty) return fallback;
    return CachedNetworkImage(imageUrl: resolveUrl(cover), fit: BoxFit.cover, placeholder: (_, __) => fallback, errorWidget: (_, __, ___) => fallback);
  }
}
