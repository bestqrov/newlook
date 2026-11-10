import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newlook/screens/onboarding_screen.dart';
import 'package:newlook/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('onboarding is remembered once completed', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final n = OnboardingNotifier(prefs);
    expect(n.state, isFalse);
    await n.complete();
    expect(OnboardingNotifier(prefs).state, isTrue);
  });

  testWidgets('welcome pages: next goes through the 4 pages to "start"', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar')],
        localizationsDelegates: [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: OnboardingScreen(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 700));
    expect(find.text('مرحبا بيك فنيولوك'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
    for (final title in ['لقا البلاصة اللي تناسبك', 'شكون فاضي دابا؟', 'احجز فثواني']) {
      await t.tap(find.text('التالي'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 700));
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('يلاه نبداو'), findsOneWidget);
  });
}
