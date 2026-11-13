import '../../l10n/app_localizations.dart';

/// أنواع المشاكل المسموح بها في `submit_order_report` — نفس ترتيب وقيم
/// الـ CHECK constraint في قاعدة البيانات.
const List<String> orderReportCategories = <String>[
  'no_show',
  'price_mismatch',
  'wrong_service',
  'rude',
  'safety',
  'fraud',
  'other',
];

String reportCategoryLabel(String value, AppLocalizations? l10n) {
  switch (value) {
    case 'no_show':
      return l10n?.reportCategoryNoShow ?? 'عدم الحضور في الميعاد';
    case 'price_mismatch':
      return l10n?.reportCategoryPriceMismatch ?? 'السعر مختلف عن المتفق عليه';
    case 'wrong_service':
      return l10n?.reportCategoryWrongService ?? 'خدمة مختلفة عن المطلوب';
    case 'rude':
      return l10n?.reportCategoryRude ?? 'تعامل غير لائق';
    case 'safety':
      return l10n?.reportCategorySafety ?? 'خطر على السلامة';
    case 'fraud':
      return l10n?.reportCategoryFraud ?? 'نصب أو احتيال';
    default:
      return l10n?.reportCategoryOther ?? 'مشكلة أخرى';
  }
}
