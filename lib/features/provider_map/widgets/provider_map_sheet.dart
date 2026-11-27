import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/models/provider_details.dart';
import '../../../core/utils/distance_format.dart';
import '../../../core/widgets/verified_badge.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة المزوّد المنبثقة من الخريطة/القائمة: هوية (أفاتار بحلقة بلون المجال
/// ونقطة حالة)، شرائح حالة/تقييم/مسافة، تخصصات، ثم «عرض الملف» و«الاتجاهات».
///
/// مستقلة عن الشاشة كي تُعرض وتُختبر وحدها؛ الشاشة تمرر الإجراءين فقط.
/// [isSelf] تعني أن هذه ورشة صاحب الحساب نفسه: شارة «ورشتك»، بلا مسافة (هي
/// على بُعد صفر) وبلا اتجاهات، وزر واحد يفتح ملفه العام.
Future<void> showProviderMapSheet(
  BuildContext context, {
  required ProviderDetails provider,
  required Map<String, String> serviceNames,
  required VoidCallback onViewProfile,
  required VoidCallback onDirections,
  bool isSelf = false,
  bool isVerified = false,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final sheetBg = isDark ? AppColors.darkSurface : Colors.white;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: sheetBg,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => ProviderMapSheet(
      provider: provider,
      serviceNames: serviceNames,
      onViewProfile: onViewProfile,
      onDirections: onDirections,
      isSelf: isSelf,
      isVerified: isVerified,
    ),
  );
}

/// وجه أفاتار المزوّد: صورة إن وُجدت، وإلا الأفاتار المختار، وإلا وجه محايد.
/// مشتركة بين علامات الخريطة وقائمة المزوّدين وبطاقة التفاصيل.
Widget providerMapAvatarFace({
  String? avatarId,
  String? avatarUrl,
  required double size,
}) {
  final url = (avatarUrl ?? '').trim();
  if (url.isNotEmpty) {
    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _defaultAvatarFace(size),
    );
  }
  final id = (avatarId ?? '').trim();
  if (id.isNotEmpty) {
    return AvatarWidget(avatarId: id, role: 'provider', size: size);
  }
  return _defaultAvatarFace(size);
}

/// الوجه الافتراضي لمزوّد بلا صورة: تدرّج هادئ وأيقونة ورشة بدل دائرة رمادية
/// بلا ملامح — الشكل القديم كان يُقرأ كخطأ تحميل.
Widget _defaultAvatarFace(double size) {
  return Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFCBD3DF), Color(0xFF9AA7B8)],
      ),
    ),
    child: Icon(
      Icons.storefront_rounded,
      color: Colors.white,
      size: size * 0.52,
    ),
  );
}

class ProviderMapSheet extends StatelessWidget {
  const ProviderMapSheet({
    super.key,
    required this.provider,
    required this.serviceNames,
    required this.onViewProfile,
    required this.onDirections,
    this.isSelf = false,
    this.isVerified = false,
  });

  final ProviderDetails provider;
  final Map<String, String> serviceNames;
  final VoidCallback onViewProfile;
  final VoidCallback onDirections;
  final bool isSelf;
  final bool isVerified;

  @override
  Widget build(BuildContext context) {
    final p = provider;
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final serviceLabels = p.services.map((s) => serviceNames[s] ?? s).toList();
    final sheetBg = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final chipBg = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final accent = AppColors.serviceAccent(
      p.services.isEmpty ? null : p.services.first,
    );
    final statusColor = p.isBusy
        ? AppColors.warning
        : p.isOnline
        ? AppColors.success
        : AppColors.error;
    final statusLabel = p.isBusy
        ? (l10n?.providerBusyNow ?? 'مشغول بطلب الآن')
        : p.isOnline
        ? (l10n?.availableNow ?? 'متاح الآن')
        : (l10n?.availabilityOfflineTitle ?? 'غير متاح حالياً');

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: chipBg,
                        borderRadius: BorderRadius.circular(21),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.5),
                          width: 1.6,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: SizedBox(
                          width: 64,
                          height: 64,
                          child: providerMapAvatarFace(
                            avatarId: p.avatarId,
                            avatarUrl: p.avatarUrl,
                            size: 64,
                          ),
                        ),
                      ),
                    ),
                    // نقطة الحالة على حد الأفاتار: تُقرأ قبل الاسم.
                    PositionedDirectional(
                      end: -2,
                      bottom: -2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: sheetBg, width: 3),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: Text(
                              p.workshopName.isNotEmpty
                                  ? p.workshopName
                                  : p.fullName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Zain',
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                                color: primary,
                              ),
                            ),
                          ),
                          if (isVerified) ...[
                            const SizedBox(width: 5),
                            const Padding(
                              padding: EdgeInsets.only(top: 3),
                              child: VerifiedBadge(size: 18),
                            ),
                          ],
                          if (isSelf) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.orangePrimary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.orangePrimary.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Text(
                                l10n?.providersMapSelfWorkshop ?? 'ورشتك',
                                style: const TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orangePrimary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (p.workshopName.isNotEmpty && p.fullName.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          p.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            color: secondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, size: 20, color: secondary),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _SheetPill(
                  background: statusColor.withValues(alpha: 0.10),
                  border: statusColor.withValues(alpha: 0.28),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                _SheetPill(
                  background: chipBg,
                  border: border,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 15,
                        color: AppColors.notifRating,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        p.ratingLabel(l10n),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isSelf)
                  _SheetPill(
                    background: chipBg,
                    border: border,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.near_me_outlined,
                          size: 14,
                          color: secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          formatApproxDistance(
                            p.distanceMeters,
                            meterUnit: l10n?.m ?? 'م',
                            kmUnit: l10n?.km ?? 'كم',
                          ),
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (serviceLabels.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: serviceLabels
                    .map(
                      (s) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Text(
                          s,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 18),
            if (isSelf)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onViewProfile();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orangePrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    l10n?.providerPublicProfileMenu ?? 'ملفي العام',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onViewProfile();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.orangePrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        l10n?.providersMapViewProfile ?? 'عرض التفاصيل',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: onDirections,
                      icon: const Icon(Icons.directions_rounded, size: 20),
                      label: Text(
                        l10n?.providersMapDirections ?? 'الاتجاهات',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.orangePrimary,
                        side: const BorderSide(color: AppColors.orangePrimary),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// شريحة صغيرة موحّدة داخل بطاقة المزوّد — حشو وتحديد واحد لكل الحالات
/// (متاح/مشغول، التقييم، المسافة) فتتراصف على سطر واحد بلا قفزات.
class _SheetPill extends StatelessWidget {
  const _SheetPill({
    required this.child,
    required this.background,
    required this.border,
  });

  final Widget child;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }
}
