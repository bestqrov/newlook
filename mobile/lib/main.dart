import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/client.dart';
import 'api/repository.dart';
import 'app.dart';
import 'push/push_service.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final api = await ApiClient.create();
  final repo = Repository(api);
  // Push notifications start in the background: never delay the first frame.
  unawaited(PushService.instance.init(onNewToken: (token) async {
    if (prefs.getBool(PushService.proKey) != true || prefs.getBool(PushService.proOffKey) == true) return;
    try {
      await repo.registerDevice(token, pushLang(prefs));
    } catch (_) {/* retried at next login */}
  }));
  runApp(ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(repo),
      prefsProvider.overrideWithValue(prefs),
    ],
    child: const NewlookApp(),
  ));
}
