/// Must match server/src/lib/common.js (the server validates against it).
const cities = ['الدار البيضاء', 'الرباط', 'مراكش', 'طنجة', 'فاس', 'أكادير', 'وجدة', 'تطوان', 'مدينة أخرى'];

const _cityNames = <String, Map<String, String>>{
  'fr': {'الدار البيضاء': 'Casablanca', 'الرباط': 'Rabat', 'مراكش': 'Marrakech', 'طنجة': 'Tanger', 'فاس': 'Fès', 'أكادير': 'Agadir', 'وجدة': 'Oujda', 'تطوان': 'Tétouan', 'مدينة أخرى': 'Autre ville'},
  'en': {'الدار البيضاء': 'Casablanca', 'الرباط': 'Rabat', 'مراكش': 'Marrakesh', 'طنجة': 'Tangier', 'فاس': 'Fez', 'أكادير': 'Agadir', 'وجدة': 'Oujda', 'تطوان': 'Tetouan', 'مدينة أخرى': 'Other city'},
  'es': {'الدار البيضاء': 'Casablanca', 'الرباط': 'Rabat', 'مراكش': 'Marrakech', 'طنجة': 'Tánger', 'فاس': 'Fez', 'أكادير': 'Agadir', 'وجدة': 'Uchda', 'تطوان': 'Tetuán', 'مدينة أخرى': 'Otra ciudad'},
};

String cityLabel(String city, String lang) => _cityNames[lang]?[city] ?? city;

/// Language picker entries: code → native name.
const languageNames = {'ar': 'العربية', 'fr': 'Français', 'en': 'English', 'es': 'Español'};
