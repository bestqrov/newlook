import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newlook/api/client.dart';
import 'package:newlook/api/models.dart';
import 'package:newlook/api/repository.dart';

void main() {
  test('sign-up sends the account then a hidden business', () async {
    final sent = <(String, String, Object?)>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      sent.add((o.method, o.path, o.data));
      h.resolve(Response(requestOptions: o, statusCode: 200, data: <String, dynamic>{}));
    }));
    final repo = Repository(ApiClient(dio));
    await repo.register(' Sara ', ' sara@mail.ma ', 'secret123');
    await repo.createBusiness(name: 'Salon Sara ', category: 'حلاقة', city: 'مراكش', phone: '0612345678');
    expect(sent[0].$1, 'POST');
    expect(sent[0].$2, '/api/auth/register');
    expect(sent[0].$3, {'name': 'Sara', 'email': 'sara@mail.ma', 'password': 'secret123'});
    expect(sent[1].$1, 'PUT');
    expect(sent[1].$2, '/api/me/business');
    expect(sent[1].$3, {'name': 'Salon Sara', 'category': 'حلاقة', 'city': 'مراكش', 'phone': '0612345678', 'published': false});
  });

  test('ProBusiness.published defaults to true when missing', () {
    expect(ProBusiness.fromJson({'id': '1', 'name': 'n', 'category': 'c'}).published, isTrue);
    expect(ProBusiness.fromJson({'id': '1', 'name': 'n', 'category': 'c', 'published': false}).published, isFalse);
  });

  test('profile edit keeps the map pin and omits extras', () {
    final d = ProDetails.fromJson({
      'business': {'name': 'Old', 'category': 'حلاقة', 'city': 'مراكش', 'published': true, 'address': {'line': 'a', 'district': 'b', 'lat': 31.6, 'lng': -8}, 'extras': {'chairs': 2}},
      'services': [{'id': 's1', 'name': 'Fade', 'price': 50, 'durationMinutes': 30}],
    });
    expect(d.published, isTrue);
    expect(d.services.single.name, 'Fade');
    final body = d.toUpdate(name: ' New ', bio: 'bio', phone: '0612345678', city: 'فاس', addressLine: 'Rue 1', district: 'Gueliz', published: false);
    expect(body['name'], 'New');
    expect(body['published'], false);
    expect(body['category'], 'حلاقة');
    expect(body['address'], {'line': 'Rue 1', 'district': 'Gueliz', 'lat': 31.6, 'lng': -8});
    expect(body.containsKey('extras'), isFalse);
    expect(body.containsKey('amenities'), isFalse);
  });

  test('services: create, update and delete hit the pro API', () async {
    final sent = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      sent.add('${o.method} ${o.path}');
      h.resolve(Response(requestOptions: o, statusCode: 200, data: <String, dynamic>{}));
    }));
    final repo = Repository(ApiClient(dio));
    await repo.saveService(name: 'Fade', price: 50, durationMinutes: 30);
    await repo.saveService(id: 'x1', name: 'Fade', price: 60, durationMinutes: 30);
    await repo.deleteService('x1');
    expect(sent, ['POST /api/me/services', 'PATCH /api/me/services/x1', 'DELETE /api/me/services/x1']);
  });
}
