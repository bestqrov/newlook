/// Ready-made search chips: (label key, Arabic keyword sent to /api/search).
/// The keyword stays Arabic in every language because service names are Arabic.
typedef Suggestion = (String labelKey, String keyword);

const _fade = ('kw.fade', 'فيد');
const _classic = ('kw.classic', 'كلاسيك');
const _beard = ('kw.beard', 'لحية');
const _shave = ('kw.shave', 'حلاقة');
const _color = ('kw.color', 'صبغة');
const _blowdry = ('kw.blowdry', 'سيشوار');
const _haircut = ('kw.haircut', 'قص');
const _hairstyle = ('kw.hairstyle', 'تسريحة');
const _keratin = ('kw.keratin', 'كيراتين');
const _facial = ('kw.facial', 'بشرة');
const _mask = ('kw.mask', 'ماسك');
const _scrub = ('kw.scrub', 'تقشير');
const _manicure = ('kw.manicure', 'مانيكير');
const _pedicure = ('kw.pedicure', 'باديكير');
const _gel = ('kw.gel', 'جل');
const _hammam = ('kw.hammam', 'حمام');
const _massage = ('kw.massage', 'مساج');
const _kessa = ('kw.kessa', 'كوميرة');
const _ghassoul = ('kw.ghassoul', 'غاسول');
const _makeup = ('kw.makeup', 'مكياج');
const _bridal = ('kw.bridal', 'عروس');
const _evening = ('kw.evening', 'سهرة');

const _byCategory = <String, List<Suggestion>>{
  'barber': [_fade, _classic, _beard, _shave],
  'women_salon': [_color, _blowdry, _haircut, _hairstyle],
  'hair': [_haircut, _color, _blowdry, _keratin],
  'skincare': [_facial, _mask, _scrub],
  'nails': [_manicure, _pedicure, _gel],
  'hammam': [_hammam, _kessa, _ghassoul, _massage],
  'makeup': [_makeup, _bridal, _evening],
};

/// Popular services when no specialty is selected.
const _popular = [_fade, _beard, _color, _blowdry, _manicure, _hammam, _massage, _makeup];

List<Suggestion> suggestionsFor(String? categoryKey) => _byCategory[categoryKey] ?? _popular;
