import 'package:supabase_flutter/supabase_flutter.dart';

/// توثيق المزوّد داخل التطبيق: أي مزوّد مرّ على تسجيله يومان صار «موثّقاً».
///
/// القاعدة تُحسب من `providers.created_at` (تاريخ إنشاء صف المزوّد) عبر منظر
/// `public_provider_profiles` المسموح بقراءته لـ authenticated — لا نكتب أي
/// شيء على الخادم، ولا نعيد سؤال القاعدة عن نفس المزوّد في هذه الجلسة.
class ProviderVerificationService {
  ProviderVerificationService._();

  static final ProviderVerificationService instance =
      ProviderVerificationService._();

  /// مدة الانتظار قبل ظهور علامة التوثيق.
  static const Duration verificationAge = Duration(days: 2);

  /// providerId → created_at (null = مقروء لكن غير موجود في المنظر).
  final Map<String, DateTime?> _createdAt = {};

  /// جلب تواريخ التسجيل لمجموعة مزوّدين غير معروفة بعد — أفضل جهد: أي فشل
  /// يُترك بدون تخزين حتى تعيده الشاشة التالية، ولا يعطّل أي واجهة.
  Future<void> ensureLoaded(Iterable<String> providerIds) async {
    final missing = providerIds
        .where((id) => id.isNotEmpty && !_createdAt.containsKey(id))
        .toSet();
    if (missing.isEmpty) return;

    try {
      final rows = await Supabase.instance.client
          .from('public_provider_profiles')
          .select('provider_id, created_at')
          .inFilter('provider_id', missing.toList());
      for (final row in rows) {
        final id = row['provider_id'] as String?;
        if (id == null) continue;
        _createdAt[id] = DateTime.tryParse(
          row['created_at'] as String? ?? '',
        )?.toUtc();
      }
      // الصفقات الغائبة تُسجَّل null حتى لا يُعاد طلبها في كل فتحة شاشة.
      for (final id in missing) {
        _createdAt.putIfAbsent(id, () => null);
      }
    } catch (_) {
      // بلا شبكة أو فشل قراءة: لا توثيق الآن، والمحاولة القادمة تعيد الجلب.
    }
  }

  /// هل المزوّد موثّق الآن؟ (متزامن — يعتمد على [ensureLoaded] قبلها).
  bool isVerified(String? providerId, {DateTime? now}) {
    if (providerId == null || providerId.isEmpty) return false;
    return isVerifiedSince(_createdAt[providerId], now ?? DateTime.now());
  }

  static bool isVerifiedSince(DateTime? createdAt, DateTime now) {
    if (createdAt == null) return false;
    return !now.toUtc().isBefore(createdAt.toUtc().add(verificationAge));
  }
}
