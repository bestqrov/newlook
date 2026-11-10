import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:newlook/home/visuals.dart';

void main() {
  const keys = ['barber', 'women_salon', 'hair', 'skincare', 'nails', 'hammam', 'makeup'];

  test('every category has a photo, unknown keys fall back', () {
    for (final k in keys) {
      expect(categoryImages[k], isNotNull, reason: k);
    }
    expect(categoryImage('unknown'), endsWith('barbershop-welcome.webp'));
  });

  test('every referenced image is bundled', () {
    final paths = {
      ...categoryImages.values, categoryImage('x'), menImage, womenImage,
      for (final s in heroSlides) s.image,
      for (final i in inspiration) i.$1,
    };
    for (final p in paths) {
      expect(File(p).existsSync(), isTrue, reason: p);
    }
  });
}
