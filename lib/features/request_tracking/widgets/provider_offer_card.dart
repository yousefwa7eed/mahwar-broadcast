import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/utils/distance_format.dart';
import '../../../core/widgets/attachments_gallery.dart';
import '../../../l10n/app_localizations.dart';

class ProviderOfferCard extends StatelessWidget {
  final String providerName;
  final String workshopName;
  final double? distanceMeters;
  final double price;
  final String currency;
  final int estimatedMinutes;
  final String? providerNotes;
  final List<String> attachments;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onCall;
  final VoidCallback? onMessage;
  final String? avatarId;
  final String? avatarUrl;

  /// هل أقرّ العميل صراحةً بما أرسله المزوّد من ملاحظات/صور؟ يُسجَّل على
  /// الخادم، وبدونه يبقى زر قبول السعر معطّلاً ما دام هناك ما يُقرّ به.
  final bool acknowledged;

  /// زر الإقرار الصريح — يظهر للمالك فقط وقبل الإقرار.
  final VoidCallback? onAcknowledge;

  /// لون مجال الخدمة — يوحّد البطاقة مع شبكة الخدمات وشاشة التتبع.
  final Color accent;

  const ProviderOfferCard({
    super.key,
    required this.providerName,
    required this.workshopName,
    this.distanceMeters,
    required this.price,
    this.currency = 'EGP',
    required this.estimatedMinutes,
    this.providerNotes,
    this.attachments = const [],
    this.accent = AppColors.orangePrimary,
    this.onAccept,
    this.onReject,
    this.onCall,
    this.onMessage,
    this.avatarId,
    this.avatarUrl,
    this.acknowledged = false,
    this.onAcknowledge,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Provider Info
          Row(
            children: [
              AvatarWidget(
                avatarId: avatarId,
                role: 'provider',
                size: 48,
                photoUrl: avatarUrl,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      providerName,
                      style: TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                    Text(
                      workshopName,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Distance & Time — Wrap بدل Row: الشريحتان تنتقلان لسطر جديد
          // عند ضيق العرض/كبر الخط بدل الفيض.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (distanceMeters != null)
                _buildInfoChip(
                  icon: Icons.location_on_outlined,
                  label: formatApproxDistance(
                    distanceMeters,
                    meterUnit: l10n?.m ?? 'م',
                    kmUnit: l10n?.km ?? 'كم',
                  ),
                  isDark: isDark,
                ),
              _buildInfoChip(
                icon: Icons.access_time_rounded,
                label: '$estimatedMinutes ${l10n?.min ?? 'دقيقة'}',
                isDark: isDark,
              ),
            ],
          ),
          const SizedBox(height: 20),

          if (providerNotes != null && providerNotes!.isNotEmpty) ...[
            _sectionLabel(
              icon: Icons.notes_rounded,
              label: l10n?.providerNotesLabel ?? 'ملاحظات المزوّد',
              isDark: isDark,
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                providerNotes!,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  height: 1.5,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // صور المزوّد (موقع العطل مثلاً) — بعنوان واضح لتُقرأ كتوضيح
          // للعميل لا كملحق عابر.
          if (attachments.isNotEmpty) ...[
            _sectionLabel(
              icon: Icons.photo_library_outlined,
              label: l10n?.providerPhotosLabel ?? 'صور أرسلها المزوّد',
              isDark: isDark,
            ),
            const SizedBox(height: 6),
            AttachmentsGallery(urls: attachments, height: 110),
            const SizedBox(height: 16),
          ],

          // Price
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  l10n?.priceOfferLabel ?? 'عرض السعر',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${price.toStringAsFixed(0)} $currency',
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // إقرار صريح بكلام المزوّد: زر يضغطه العميل بنفسه، ويُسجَّل على
          // الخادم بوقته. يظهر فقط حين أرسل المزوّد ما يُقرّ به (ملاحظات/صور)،
          // ويُقفل زر القبول حتى يتم الإقرار.
          if (onAcknowledge != null || acknowledged) ...[
            _AcknowledgeTile(
              acknowledged: acknowledged,
              isDark: isDark,
              onTap: onAcknowledge,
            ),
            const SizedBox(height: 14),
          ],

          // Action Buttons — أسلوب مبسّط: قرار أساسي أخضر ممتلئ وقرار ثانوي
          // نصي هادئ، بنفس نمط بطاقة الرئيسية.
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton(
                  onPressed: onAccept,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    l10n?.acceptPrice ?? 'قبول السعر',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 2,
                child: TextButton(
                  onPressed: onReject,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    l10n?.rejectOfferShort ?? 'رفض',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Contact Buttons (shown after acceptance)
          if (onCall != null || onMessage != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (onCall != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onCall,
                      icon: const Icon(Icons.phone_rounded, size: 18),
                      label: Text(l10n?.call ?? 'اتصال'),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.success),
                        foregroundColor: AppColors.success,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                if (onCall != null && onMessage != null) const SizedBox(width: 12),
                if (onMessage != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onMessage,
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: Text(l10n?.message ?? 'رسالة'),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.orangePrimary),
                        foregroundColor: AppColors.orangePrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionLabel({
    required IconData icon,
    required String label,
    required bool isDark,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: accent),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// صف الإقرار الصريح بكلام المزوّد: زر واحد هادئ يتحول لعلامة تحقق بعد
/// التسجيل، ولا يُشترط إلا حين أرسل المزوّد فعلاً ما يُقرّ به.
class _AcknowledgeTile extends StatelessWidget {
  const _AcknowledgeTile({
    required this.acknowledged,
    required this.isDark,
    this.onTap,
  });

  final bool acknowledged;
  final bool isDark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final muted = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Material(
      color: acknowledged
          ? AppColors.success.withValues(alpha: 0.10)
          : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: acknowledged ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: acknowledged
                  ? AppColors.success.withValues(alpha: 0.35)
                  : border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                acknowledged
                    ? Icons.verified_rounded
                    : Icons.check_circle_outline_rounded,
                size: 20,
                color: acknowledged ? AppColors.success : muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  acknowledged
                      ? (l10n?.ownerAckOfferDone ??
                            'تم تسجيل موافقتك على كلام المزوّد')
                      : (l10n?.ownerAckOfferButton ?? 'أوافق على ما ذكره المزوّد'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: acknowledged
                        ? AppColors.success
                        : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
