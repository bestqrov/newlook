import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  GoRoute(path: '/pro', builder: (_, __) => const ProScreen()),
]);

class NewlookApp extends ConsumerWidget {
  const NewlookApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider).valueOrNull;
    final chosen = ref.watch(languageProvider);
    return MaterialApp.router(
      title: 'NewLook',
      debugShowCheckedModeBanner: false,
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
