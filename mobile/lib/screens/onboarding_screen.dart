import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../home/visuals.dart';
import '../l10n/strings.dart';
import '../state/providers.dart';
import '../theme/brand.dart';

/// Four animated pages explaining the app, shown once on first launch.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> with SingleTickerProviderStateMixin {
  static const pages = 4;
  final _page = PageController();
  int _index = 0;
  // Gentle floating motion for the decorative chips.
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);

  @override
  void dispose() {
    _page.dispose();
    _float.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(onboardingProvider.notifier).complete();
    if (mounted) context.go('/');
  }

  void _next() => _index == pages - 1
      ? _finish()
      : _page.nextPage(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final last = _index == pages - 1;
    return Scaffold(
      backgroundColor: brandDark,
      body: Container(
        decoration: const BoxDecoration(gradient: brandGradient),
        child: SafeArea(child: Column(children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AnimatedOpacity(
              opacity: last ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: TextButton(onPressed: last ? null : _finish, child: Text(s.t('ob.skip'), style: const TextStyle(color: Colors.white70))),
            ),
          ),
          Expanded(child: PageView.builder(
            controller: _page,
            itemCount: pages,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => _Page(index: i, active: i == _index, float: _float),
          )),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < pages; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == _index ? 26 : 8, height: 8,
                decoration: BoxDecoration(color: i == _index ? brandGold : Colors.white24, borderRadius: BorderRadius.circular(4)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: SizedBox(width: double.infinity, height: 54, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: brandGold, foregroundColor: brandDark, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: _next,
              child: Text(last ? s.t('ob.start') : s.t('ob.next'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            )),
          ),
        ])),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.index, required this.active, required this.float});
  final int index;
  final bool active;
  final Animation<double> float;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final n = index + 1;
    // Each page fades and slides in when it becomes active.
    return TweenAnimationBuilder<double>(
      key: ValueKey('$index-$active'),
      tween: Tween(begin: active ? 0 : 1, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 30 * (1 - t)), child: child)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(children: [
          Expanded(child: Center(child: _Visual(index: index, float: float))),
          Text(s.t('ob.$n.title'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: brandGoldLight, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text(s.t('ob.$n.text'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5)),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}

/// Illustration for each page: the logo, then photos with floating "UI" chips.
class _Visual extends StatelessWidget {
  const _Visual({required this.index, required this.float});
  final int index;
  final Animation<double> float;

  Widget _photo(String asset, {double w = 200, double h = 250, double angle = 0}) => Transform.rotate(
        angle: angle,
        child: Container(
          width: w, height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: brandGold.withOpacity(0.6), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 12))],
            image: DecorationImage(image: AssetImage(asset), fit: BoxFit.cover),
          ),
        ),
      );

  Widget _chip(String text, {Color bg = Colors.white, Color fg = brandDark, IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(30), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6))]),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
          Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 13)),
        ]),
      );

  /// Moves a child up and down with the shared float animation (phase shifts per chip).
  Widget _floating(Widget child, double phase) => AnimatedBuilder(
        animation: float,
        builder: (_, c) => Transform.translate(offset: Offset(0, 8 * math.sin((float.value + phase) * math.pi)), child: c),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    switch (index) {
      case 0:
        return _floating(Image.asset(logoAsset, width: 250, height: 250), 0);
      case 1:
        return SizedBox(width: 320, height: 300, child: Stack(alignment: Alignment.center, children: [
          PositionedDirectional(start: 10, top: 20, child: _photo(categoryImage('barber'), w: 170, h: 220, angle: -0.08)),
          PositionedDirectional(end: 10, top: 40, child: _photo(categoryImage('women_salon'), w: 170, h: 220, angle: 0.08)),
          PositionedDirectional(start: 0, bottom: 10, child: _floating(_chip(s.t('kw.fade'), icon: Icons.content_cut), 0)),
          PositionedDirectional(end: 0, bottom: 30, child: _floating(_chip(s.t('kw.color'), icon: Icons.brush), 0.5)),
          Positioned(top: 0, child: _floating(_chip('📍 ${s.t('home.allCities')}'), 0.25)),
        ]));
      case 2:
        return SizedBox(width: 320, height: 300, child: Stack(alignment: Alignment.center, children: [
          _photo(heroSlides.first.image, w: 230, h: 270),
          PositionedDirectional(end: 4, top: 26, child: _floating(_chip(s.t('live.free'), bg: const Color(0xFF15803D), fg: Colors.white, icon: Icons.circle), 0)),
          PositionedDirectional(start: 4, bottom: 30, child: _floating(Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12)]),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(s.t('queue.youAre'), style: const TextStyle(color: brandDark, fontSize: 11)),
              const Text('2', style: TextStyle(color: brandPurple, fontSize: 30, fontWeight: FontWeight.bold)),
            ]),
          ), 0.6)),
        ]));
      default:
        return SizedBox(width: 320, height: 300, child: Stack(alignment: Alignment.center, children: [
          _photo(categoryImage('hammam'), w: 230, h: 270),
          PositionedDirectional(start: 0, top: 30, child: _floating(_chip('${s.day(3)} · 16:00', icon: Icons.event), 0.2)),
          PositionedDirectional(end: 0, bottom: 34, child: _floating(_chip(s.t('profile.whatsapp'), bg: const Color(0xFF25D366), icon: Icons.chat), 0.7)),
        ]));
    }
  }
}
