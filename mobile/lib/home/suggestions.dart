/// Ready-made search chips: (label key, Arabic keyword sent to /api/search).
/// The keyword stays Arabic in every language because service names are Arabic.
typedef Suggestion = (String labelKey, String keyword);

const _fade = ('kw.fade', 'فيد');
const _classic = ('kw.classic', 'كلاسيك');
const _beard = ('kw.beard', 'لحية');
const _shave = ('kw.shave', 'حلاقة الراس');
const _color = ('kw.color', 'صباغة');
const _blowdry = ('kw.blowdry', 'سيشوار');
const _haircut = ('kw.haircut', 'قص');
const _hairstyle = ('kw.hairstyle', 'تسريحة');
const _keratin = ('kw.keratin', 'كيراتين');
const _facial = ('kw.facial', 'سوان الوجه');
const _mask = ('kw.mask', 'ماسك');
const _scrub = ('kw.scrub', 'كوماج');
const _manicure = ('kw.manicure', 'مانيكير');
const _pedicure = ('kw.pedicure', 'باديكير');
const _gel = ('kw.gel', 'جل');
const _hammam = ('kw.hammam', 'حمام بلدي');
const _massage = ('kw.massage', 'ماساج');
const _kessa = ('kw.kessa', 'الكيس');
const _ghassoul = ('kw.ghassoul', 'الغاسول');
const _makeup = ('kw.makeup', 'ماكياج');
const _bridal = ('kw.bridal', 'ماكياج عروسة');
const _evening = ('kw.evening', 'ماكياج سهرة');

const _hotTowel = ('kw.hotTowel', 'فوطة');
const _moustache = ('kw.moustache', 'الشلاغم');
const _beardColor = ('kw.beardColor', 'صباغة اللحية');
const _protein = ('kw.protein', 'بروتين');
const _lissage = ('kw.lissage', 'ليساج');
const _hairLoss = ('kw.hairLoss', 'طيحان الشعر');
const _oilBath = ('kw.oilBath', 'حمام الزيت');
const _detox = ('kw.detox', 'ديتوكس');
const _waxing = ('kw.waxing', 'الحلاوة');
const _tbrima = ('kw.tbrima', 'تبريمة');
const _beldi = ('kw.beldi', 'الصابون البلدي');
const _oilMassage = ('kw.oilMassage', 'ماساج بالزيوت');

const _byCategory = <String, List<Suggestion>>{
  'barber': [_fade, _classic, _beard, _shave, _hotTowel, _moustache, _beardColor, _protein, _lissage, _hairLoss, _facial, _manicure],
  'women_salon': [_color, _blowdry, _haircut, _hairstyle, _hammam, _oilBath, _protein, _lissage, _massage, _detox],
  'hair': [_haircut, _color, _blowdry, _keratin, _protein, _lissage, _oilBath, _mask, _hairLoss],
  'skincare': [_facial, _mask, _scrub, _detox, _waxing],
  'nails': [_manicure, _pedicure, _gel],
  'hammam': [_hammam, _kessa, _tbrima, _beldi, _ghassoul, _massage, _oilMassage, _oilBath, _detox],
  'makeup': [_makeup, _bridal, _evening],
};

/// Popular services when no specialty is selected.
const _popular = [_fade, _beard, _color, _blowdry, _manicure, _hammam, _massage, _makeup];

List<Suggestion> suggestionsFor(String? categoryKey) => _byCategory[categoryKey] ?? _popular;
