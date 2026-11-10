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
}
