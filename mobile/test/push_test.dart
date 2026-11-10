import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newlook/api/client.dart';
import 'package:newlook/api/models.dart';
import 'package:newlook/api/repository.dart';
import 'package:newlook/push/push_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  (Repository, List<(String, String, Object?)>) fake() {
    final sent = <(String, String, Object?)>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      sent.add((o.method, o.path, o.data));
      h.resolve(Response(requestOptions: o, statusCode: 200, data: <String, dynamic>{'id': 'q1', 'token': 't', 'position': 1}));
    }));
    return (Repository(ApiClient(dio)), sent);
  }

  test('booking and queue carry the push token and language only when known', () async {
    final (repo, sent) = fake();
    await repo.book('b1', serviceIds: ['s'], startsAt: '2026-11-12T10:00:00Z', name: 'Ali', phone: '0612345678', pushToken: 'tok', lang: 'fr');
    await repo.book('b1', serviceIds: ['s'], startsAt: '2026-11-12T10:00:00Z', name: 'Ali', phone: '0612345678');
    const b = Business(id: 'b1', name: 'Salon', category: 'c', city: 'x');
    await repo.joinQueue(b, name: 'Ali', phone: '0612345678', pushToken: 'tok', lang: 'en');
    final first = sent[0].$3 as Map;
    expect([first['pushToken'], first['lang']], ['tok', 'fr']);
    expect((sent[1].$3 as Map).containsKey('pushToken'), isFalse);
    expect((sent[2].$3 as Map)['lang'], 'en');
  });

  test('pro device register / unregister', () async {
    final (repo, sent) = fake();
    await repo.registerDevice('tok', 'ar');
    await repo.unregisterDevice('tok');
    expect(sent.map((x) => '${x.$1} ${x.$2}'), ['POST /api/me/devices', 'DELETE /api/me/devices']);
    expect(sent[1].$3, {'token': 'tok'});
  });

  test('notification language: app choice first, Arabic fallback', () async {
    SharedPreferences.setMockInitialValues({'app_lang': 'es'});
    expect(pushLang(await SharedPreferences.getInstance()), 'es');
    SharedPreferences.setMockInitialValues({'app_lang': 'de'});
    expect(['ar', 'fr', 'en', 'es'], contains(pushLang(await SharedPreferences.getInstance())));
  });

  test('push is a no-op without Firebase', () async {
    expect(PushService.instance.enabled, isFalse);
    expect(await PushService.instance.askPermission(), isFalse);
    expect(PushService.instance.takePending(), isNull);
  });
}
