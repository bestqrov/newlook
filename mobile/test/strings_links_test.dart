import 'package:flutter_test/flutter_test.dart';
import 'package:newlook/api/client.dart';
import 'package:newlook/api/models.dart';
import 'package:newlook/home/suggestions.dart';
import 'package:newlook/l10n/strings.dart';
import 'package:newlook/l10n/strings_more.dart';
import 'package:newlook/values.dart';
import 'package:newlook/util/links.dart';

void main() {
  test('translations with arguments in ar and fr', () {
    expect(S('ar').t('live.waiting', {'n': 2, 'm': 30}), '2 فالانتظار ≈ 30 دقيقة');
    expect(S('fr').t('live.waiting', {'n': 2, 'm': 30}), '2 en attente ≈ 30 min');
    expect(S('fr').t('unknown.key'), 'unknown.key');
  });

  test('booking WhatsApp message carries every detail', () {
    final text = S('ar').t('book.waText', {'business': 'أمين الحلاق', 'service': 'قصة فيد', 'when': 'الأربعاء 11/11 16:00', 'name': 'Ali', 'phone': '0612345678'});
    expect(text, contains('أمين الحلاق'));
    expect(text, contains('قصة فيد'));
    expect(text, contains('11/11 16:00'));
    expect(text, contains('Ali'));
    expect(text, contains('0612345678'));
    expect(text, isNot(contains('{')));
    final uri = whatsappUri('0612345678', text)!;
    expect(uri.host, 'wa.me');
    expect(Uri.decodeComponent(uri.query.substring(5)), text);
  });

  test('error messages from API codes', () {
    expect(S('ar').error(ApiException('slot_unavailable', 409)), 'هاد الوقت ما بقاش متاح. اختار وقت آخر.');
    expect(S('fr').error(ApiException('network', 0)), 'Pas de connexion. Vérifiez Internet.');
    expect(S('ar').error(ApiException('weird', 429)), S('ar').t('err.rate'));
    expect(S('ar').error(Exception('x')), S('ar').t('err.error'));
  });

  test('every key exists in all four languages', () {
    for (final e in strings.entries) {
      expect(e.value['ar'], isNotNull, reason: e.key);
      expect(e.value['fr'], isNotNull, reason: e.key);
      expect(stringsMore[e.key]?['en'], isNotNull, reason: 'en ${e.key}');
      expect(stringsMore[e.key]?['es'], isNotNull, reason: 'es ${e.key}');
    }
    expect(stringsMore.keys.where((k) => !strings.containsKey(k)), isEmpty);
  });

  test('English and Spanish lookups, unknown language falls back to Arabic', () {
    expect(S('en').t('live.waiting', {'n': 2, 'm': 30}), '2 waiting ≈ 30 min');
    expect(S('es').t('home.availableNow'), 'Pueden atenderte ahora');
    expect(S('de').t('home.availableNow'), 'ممكن نستقبلوك دابا');
  });

  test('every quick-search chip has a translated label', () {
    for (final key in [null, 'barber', 'women_salon', 'hair', 'skincare', 'nails', 'hammam', 'makeup']) {
      final list = suggestionsFor(key);
      expect(list, isNotEmpty);
      for (final (label, keyword) in list) {
        expect(strings.containsKey(label), isTrue, reason: label);
        expect(keyword, isNotEmpty);
      }
    }
  });

  test('city names in every language', () {
    expect(cityLabel('مراكش', 'en'), 'Marrakesh');
    expect(cityLabel('طنجة', 'es'), 'Tánger');
    expect(cityLabel('فاس', 'ar'), 'فاس');
  });

  test('waNumber normalises Moroccan numbers', () {
    expect(waNumber('06 12 34 56 78'), '212612345678');
    expect(waNumber('+212612345678'), '212612345678');
    expect(waNumber('00212612345678'), '212612345678');
    expect(waNumber('612345678'), '212612345678');
    expect(waNumber('123'), '');
    expect(isValidPhone('0712345678'), isTrue);
  });

  test('directions prefer coordinates', () {
    const b = Business(id: 'x', name: 'N', category: 'c', city: 'مراكش', address: Address(line: 'Rue 1', lat: 31.6, lng: -8.0));
    expect(directionsUri(b).toString(), 'https://www.google.com/maps/dir/?api=1&destination=31.6,-8.0');
    const c = Business(id: 'x', name: 'N', category: 'c', city: 'Fes', address: Address(line: 'Rue 1'));
    expect(directionsUri(c).queryParameters['query'], 'Rue 1, Fes');
  });
}
