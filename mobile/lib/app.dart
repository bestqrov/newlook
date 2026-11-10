import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'push/push_service.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/pro_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/ticket_screen.dart';
import 'state/providers.dart';
import 'l10n/strings.dart';
import 'theme/category_theme.dart';

final _router = GoRouter(initialLocation: '/splash', routes: [
  GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
  GoRoute(path: '/welcome', builder: (_, __) => const OnboardingScreen()),
  GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
  GoRoute(path: '/b/:id', builder: (_, st) => ProfileScreen(id: st.pathParameters['id']!)),
  GoRoute(path: '/ticket', builder: (_, __) => const TicketScreen()),
  GoRoute(path: '/pro', builder: (_, st) => ProScreen(openDay: st.uri.queryParameters['day'])),
]);

/// Shows in-app banners for notifications that arrive while the app is open.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Where a tapped notification leads (data sent by server/src/lib/notify.js).
void openFromPush(Map<String, String> d) {
  switch (d['type']) {
    case 'booking':
      _router.push('/pro?day=${d['day'] ?? ''}');
    case 'queue':
      _router.push('/pro');
    case 'client_booking':
      final id = d['businessId'] ?? '';
      if (id.isNotEmpty) _router.push('/b/$id');
    case 'queue_turn':
      _router.push('/ticket');
  }
}

class NewlookApp extends ConsumerStatefulWidget {
  const NewlookApp({super.key});
  @override
  ConsumerState<NewlookApp> createState() => _NewlookAppState();
}

class _NewlookAppState extends ConsumerState<NewlookApp> {
  final _subs = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    final push = PushService.instance;
    _subs.add(push.opened.listen(openFromPush));
    _subs.add(push.foreground.listen((m) {
      final ctx = messengerKey.currentContext;
      final n = m.notification;
      if (ctx == null || n == null) return;
      final data = m.data.map((k, v) => MapEntry(k, '$v'));
      messengerKey.currentState?.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.title ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
          if ((n.body ?? '').isNotEmpty) Text(n.body!),
        ]),
        action: SnackBarAction(label: S.of(ctx).t('push.open'), onPressed: () => openFromPush(data)),
      ));
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider).valueOrNull;
    final chosen = ref.watch(languageProvider);
    return MaterialApp.router(
      title: 'NewLook',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: themeFor(catalog?.fallback.theme ?? fallbackCategoryTheme),
      routerConfig: _router,
      locale: chosen == null ? null : Locale(chosen),
      supportedLocales: [for (final l in supportedLangs) Locale(l)],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      // No language chosen in the app: follow the phone if supported, otherwise Arabic (RTL).
      localeResolutionCallback: (device, _) => supportedLangs.contains(device?.languageCode) ? Locale(device!.languageCode) : const Locale('ar'),
    );
  }
}
