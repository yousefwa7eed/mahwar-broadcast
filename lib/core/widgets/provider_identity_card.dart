import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../constants/avatar_config.dart';
import '../models/provider_details.dart';
import 'pulsing_dot.dart';
import 'verified_badge.dart';

/// بطاقة هوية المزوّد العليا — نفس تدرّج لون مجال الخدمة الذي اختاره العميل
/// (مثل بانر قائمة المزوّدين)، فتظهر الشاشة كامتداد للمسار بدل شاشة منفصلة.
///
/// الترتيب: الأفاتار أعلى البيانات، ثم صفٌّ فيه الاسم والتقييم وحالة التوفّر
/// على يمين البطاقة، ورمز QR على يسارها، ثم التخصصات في الأسفل. [footer] يبقى
/// للإجراء الخاص بكل شاشة (زر «عرض الملف الشخصي» في شاشة التفاصيل).
class ProviderIdentityCard extends StatelessWidget {
  const ProviderIdentityCard({
    super.key,
    required this.provider,
    required this.accent,
    required this.qrData,
    this.serviceLabels = const [],
    this.isVerified = false,
    this.footer,
  });

  final ProviderDetails provider;

  /// هل مرّ على تسجيل المزوّد يومان فأصبح موثّقاً — تُعرض العلامة الزرقاء بجوار اسمه.
  final bool isVerified;

  /// لون هوية مجال الخدمة — يرسم التدرّج والظلّ.
  final Color accent;

  /// وجهة رمز QR (رابط الملف العام للمزوّد).
  final String qrData;

  /// أسماء التخصصات بلغة العارض (جاهزة للعرض).
  final List<String> serviceLabels;

  final Widget? footer;

  static const Color _ink = Color(0xFF17171B);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gradientStart = Color.lerp(_ink, accent, 0.30)!;
    final gradientEnd = Color.lerp(_ink, accent, 0.72)!;
    final statusColor = provider.isBusy
        ? AppColors.warning
        : (provider.isOnline ? AppColors.success : AppColors.error);
    final statusLabel = provider.isBusy
        ? (l10n?.providerBusyNow ?? 'مشغول بطلب الآن')
        : provider.isOnline
        ? (l10n?.availableNow ?? 'متاح الآن')
        : (l10n?.availabilityOfflineTitle ?? 'غير متاح حالياً');
    final title = provider.workshopName.isNotEmpty
        ? provider.workshopName
        : provider.fullName;
    final hasSubtitle =
        provider.fullName.isNotEmpty && provider.workshopName.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [gradientStart, gradientEnd],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.26),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: AvatarWidget(
              avatarId: provider.avatarId,
              role: 'provider',
              size: 78,
              photoUrl: provider.avatarUrl,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Zain',
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (isVerified) ...[
                          const SizedBox(width: 6),
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: VerifiedBadge(size: 20),
                          ),
                        ],
                      ],
                    ),
                    if (hasSubtitle) ...[
                      const SizedBox(height: 2),
                      Text(
                        provider.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: AppColors.notifRating,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            provider.ratingLabel(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 12, 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PulsingDot(color: statusColor),
                          const SizedBox(width: 6),
                          Text(
                            statusLabel,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              _QrTile(data: qrData),
            ],
          ),
          if (serviceLabels.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final label in serviceLabels)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 14),
            Divider(
              height: 1,
              thickness: 1,
              color: Colors.white.withValues(alpha: 0.16),
            ),
            const SizedBox(height: 12),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// رمز QR على مربّع أبيض — يبقى مقروءاً فوق أي تدرّج.
class _QrTile extends StatelessWidget {
  const _QrTile({required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: QrImageView(
        data: data,
        version: QrVersions.auto,
        size: 72,
        backgroundColor: Colors.white,
        padding: EdgeInsets.zero,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Colors.black,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Colors.black,
        ),
      ),
    );
  }
}
