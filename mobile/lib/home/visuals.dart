/// Bundled artwork for the home screen (same photos as the website).
const _dir = 'assets/images';

/// One photo per category key (falls back to the barber shop).
const categoryImages = <String, String>{
  'barber': '$_dir/work-clean-fade.webp',
  'women_salon': '$_dir/beauty-salon-women.webp',
  'hair': '$_dir/work-natural-texture.webp',
  'skincare': '$_dir/barber-salma-bennani.webp',
  'nails': '$_dir/beauty-nails-studio.webp',
  'hammam': '$_dir/beauty-spa-hammam.webp',
  'makeup': '$_dir/barber-salma-bennani.webp',
};

String categoryImage(String key) => categoryImages[key] ?? '$_dir/barbershop-welcome.webp';

class HeroSlide {
  const HeroSlide({required this.image, required this.titleKey, required this.categoryKey});
  final String image, titleKey, categoryKey;
}

const heroSlides = [
  HeroSlide(image: '$_dir/moroccan-barber-hero.webp', titleKey: 'hero.men', categoryKey: 'barber'),
  HeroSlide(image: '$_dir/beauty-salon-women.webp', titleKey: 'hero.women', categoryKey: 'women_salon'),
  HeroSlide(image: '$_dir/beauty-spa-hammam.webp', titleKey: 'hero.spa', categoryKey: 'hammam'),
  HeroSlide(image: '$_dir/beauty-nails-studio.webp', titleKey: 'hero.nails', categoryKey: 'nails'),
];

const menImage = '$_dir/barbershop-welcome.webp';
const womenImage = '$_dir/work-natural-texture.webp';

/// "Inspiration" strip: photo + the style it shows.
const inspiration = [
  ('$_dir/work-clean-fade.webp', 'insp.fade', 'barber'),
  ('$_dir/work-classic-cut.webp', 'insp.classic', 'barber'),
  ('$_dir/work-beard-shaping.webp', 'insp.beard', 'barber'),
  ('$_dir/work-natural-texture.webp', 'insp.curls', 'hair'),
  ('$_dir/beauty-nails-studio.webp', 'insp.nails', 'nails'),
  ('$_dir/beauty-salon-women.webp', 'insp.salon', 'women_salon'),
];
