import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app.dart' show openFromPush;
import '../l10n/strings.dart';
import '../push/push_service.dart';
import '../state/providers.dart';
import '../theme/brand.dart';

/// Animated launch screen: the logo grows in, a golden light sweeps across it,
/// then the name and tagline appear. Meanwhile the catalog loads.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final Animation<double> _scale = Tween(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: _c, curve: const Interval(0, 0.55, curve: Curves.easeOutBack)));
  late final Animation<double> _logoFade = CurvedAnimation(parent: _c, curve: const Interval(0, 0.35, curve: Curves.easeOut));
  late final Animation<double> _shine = CurvedAnimation(parent: _c, curve: const Interval(0.35, 0.85, curve: Curves.easeInOut));
  late final Animation<double> _textFade = CurvedAnimation(parent: _c, curve: const Interval(0.55, 0.95, curve: Curves.easeOut));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    // Start loading the catalog now; after the animation wait at most 1.5 s more for it.
    final catalog = ref.read(catalogProvider.future);
    await _c.forward();
    try {
      await catalog.timeout(const Duration(milliseconds: 1500));
    } catch (_) {/* offline or slow: the home screen retries */}
    if (!mounted) return;
    final onboarded = ref.read(onboardingProvider);
    context.go(onboarded ? '/' : '/welcome');
    // Opened by tapping a notification: continue to its screen.
    final pending = PushService.instance.takePending();
    if (onboarded && pending != null) openFromPush(pending);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final size = math.min(MediaQuery.of(context).size.width * 0.62, 280.0);
    return Scaffold(
      backgroundColor: brandDark,
      body: Container(
        decoration: const BoxDecoration(gradient: brandGradient),
        child: Center(child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Column(mainAxisSize: MainAxisSize.min, children: [
            Opacity(
              opacity: _logoFade.value,
              child: Transform.scale(
                scale: _scale.value,
                child: ShaderMask(
                  // A band of light moves across the gold logo.
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (rect) {
                    final x = -1.5 + 3.0 * _shine.value;
                    return LinearGradient(
                      begin: Alignment(x - 0.4, -1), end: Alignment(x + 0.4, 1),
                      colors: const [Color(0x00FFFFFF), Color(0x88FFF6DD), Color(0x00FFFFFF)],
                    ).createShader(rect);
                  },
                  child: Image.asset(logoAsset, width: size, height: size),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Opacity(opacity: _textFade.value, child: Transform.translate(
              offset: Offset(0, 12 * (1 - _textFade.value)),
              child: Column(children: [
                Text(s.t('app.name'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: brandGoldLight, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                const SizedBox(height: 6),
                Text(s.t('splash.tagline'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
              ]),
            )),
          ]),
        )),
      ),
    );
  }
}
