import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';
import '../api/repository.dart';

/// Overridden in main() once the HTTP client and preferences are ready.
final repositoryProvider = Provider<Repository>((ref) => throw UnimplementedError('repositoryProvider'));
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefsProvider'));

/// Loaded once per app start.
final catalogProvider = FutureProvider<Catalog>((ref) => ref.watch(repositoryProvider).catalog());

/// The client's current walk-in ticket (one at a time), kept across restarts.
class TicketNotifier extends StateNotifier<QueueTicket?> {
  TicketNotifier(this.prefs) : super(_read(prefs));
  final SharedPreferences prefs;
  static const storageKey = 'queue_ticket';

  static QueueTicket? _read(SharedPreferences p) {
    final raw = p.getString(storageKey);
    if (raw == null) return null;
    try {
      final t = QueueTicket.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      bool bad(String v) => v.isEmpty || v == 'null';
      if (bad(t.id) || bad(t.token) || bad(t.businessId)) return null;
      return t;
    } catch (_) {
      return null;
    }
  }

  Future<void> set(QueueTicket? ticket) async {
    state = ticket;
    if (ticket == null) {
      await prefs.remove(storageKey);
    } else {
      await prefs.setString(storageKey, jsonEncode(ticket.toJson()));
    }
  }
}

final ticketProvider = StateNotifierProvider<TicketNotifier, QueueTicket?>((ref) => TicketNotifier(ref.watch(prefsProvider)));

/// Whether the welcome pages were already shown on this device.
class OnboardingNotifier extends StateNotifier<bool> {
  OnboardingNotifier(this.prefs) : super(prefs.getBool(storageKey) ?? false);
  final SharedPreferences prefs;
  static const storageKey = 'onboarding_done';

  Future<void> complete() async {
    state = true;
    await prefs.setBool(storageKey, true);
  }
}

final onboardingProvider = StateNotifierProvider<OnboardingNotifier, bool>((ref) => OnboardingNotifier(ref.watch(prefsProvider)));

/// Language chosen in the app ("ar", "fr", "en", "es"), or null to follow the phone.
class LanguageNotifier extends StateNotifier<String?> {
  LanguageNotifier(this.prefs) : super(_read(prefs));
  final SharedPreferences prefs;
  static const storageKey = 'app_lang';
  static const allowed = ['ar', 'fr', 'en', 'es'];

  static String? _read(SharedPreferences p) {
    final v = p.getString(storageKey);
    return allowed.contains(v) ? v : null;
  }

  Future<void> set(String? lang) async {
    state = allowed.contains(lang) ? lang : null;
    if (state == null) {
      await prefs.remove(storageKey);
    } else {
      await prefs.setString(storageKey, state!);
    }
  }
}

final languageProvider = StateNotifierProvider<LanguageNotifier, String?>((ref) => LanguageNotifier(ref.watch(prefsProvider)));
