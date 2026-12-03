import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/services/server_clock.dart';
import '../../../core/utils/distance_format.dart';
import '../../../core/widgets/attachments_gallery.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/order_meta_row.dart';
import '../../../l10n/app_localizations.dart';
import 'order_live_badge.dart';

/// بطاقة الطلب الواصل للمزوّد في لوحة التحكم.
///
/// ملخّص كامل قبل أي قرار: الخدمة المطلوبة، العميل، السيارة، عنوان العطل
/// بالعربية والمسافة، ملاحظات العميل، الصور المرفقة، ومهلة الرد بعدّاد مباشر.
/// البطاقة نفسها قابلة للضغط لفتح الطلب (شاشة عرض السعر) حيث يرى التفاصيل
/// كاملة ويحدد السعر.
class NearbyRequestCard extends StatelessWidget {
  final String customerName;
  final String carMake;
  final String carModel;
  final int carYear;
  final String? brandId;
  final String? carTrim;
  final String? carColor;
  final String? carPlate;
  final String issueType;
  final double? distanceMeters;
  final String address;
  final String? notes;
  final List<String> attachments;
  final DateTime? createdAt;
  final DateTime? deadline;
  final VoidCallback? onOpen;
  final VoidCallback? onReject;
  final VoidCallback? onLocationTap;
  final String? customerAvatarId;
  final String? customerAvatarUrl;

  /// نص الزر الأساسي — «إسناد لوحدة» عند مدير المؤسسة بدل «عرض الطلب».
  final String? primaryLabel;

  /// تنبيه داخل البطاقة (رفض سواق/انتهاء عروض) يسبق الأزرار مباشرة.
  final String? notice;

  const NearbyRequestCard({
    super.key,
    this.customerName = '',
    required this.carMake,
    required this.carModel,
    required this.carYear,
    this.brandId,
    this.carTrim,
    this.carColor,
    this.carPlate,
    required this.issueType,
    required this.distanceMeters,
    required this.address,
    this.notes,
    this.attachments = const [],
    this.createdAt,
    this.deadline,
    this.onOpen,
    this.onReject,
    this.onLocationTap,
    this.customerAvatarId,
    this.customerAvatarUrl,
    this.primaryLabel,
    this.notice,
  });

  String _carDetails() => [
    if (carTrim != null && carTrim!.trim().isNotEmpty) carTrim!,
    if (carColor != null && carColor!.trim().isNotEmpty) carColor!,
    if (carPlate != null && carPlate!.trim().isNotEmpty) carPlate!,
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final customerDisplayName = customerName.isEmpty
        ? (l10n?.notificationCustomerFallback ?? 'العميل')
        : customerName;
    final carDetails = _carDetails();
    final customerNotes = notes?.trim() ?? '';
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return GestureDetector(
      // الحشو حول المحتوى جزء من البطاقة، فيُفتح الطلب من أي نقطة فيها.
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(16),
          // إطار برتقالي خفيف: يفرّق الطلب الواصل الجديد عن بقية الطلبات
          // النشطة دون صخب بصري.
          border: Border.all(
            color: AppColors.orangePrimary.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // شارة «طلب جديد» + مدة الانتظار + المسافة التقريبية.
            OrderMetaRow(
              gap: 8,
              badge: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.orangePrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  l10n?.providerNewOrderBadge ?? 'طلب جديد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.orangePrimary,
                  ),
                ),
              ),
              middle: OrderLiveBadge(
                createdAt: createdAt,
                dotColor: AppColors.success,
              ),
              trailing: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurface
                      : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: secondary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        formatApproxDistance(
                          distanceMeters,
                          meterUnit: l10n?.m ?? 'م',
                          kmUnit: l10n?.km ?? 'كم',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // الخدمة المطلوبة — أول ما يحتاجه المزوّد ليعرف طبيعة الطلب.
            Row(
              children: [
                const Icon(
                  Icons.build_rounded,
                  size: 18,
                  color: AppColors.orangePrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    issueType,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Customer name
            Row(
              children: [
                AvatarWidget(
                  avatarId: customerAvatarId,
                  role: 'car_owner',
                  size: 36,
                  photoUrl: customerAvatarUrl,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    customerDisplayName,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // Car info
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: BrandMark(brandId: brandId, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$carMake $carModel $carYear',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                      if (carDetails.isNotEmpty)
                        Text(
                          carDetails,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // Location (Arabic address) — tap to open full map
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onLocationTap,
              child: Row(
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 16,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      address.isEmpty
                          ? (l10n?.locationUnavailable ?? 'الموقع غير متاح')
                          : address,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onLocationTap != null)
                    Icon(
                      Icons.open_in_full_rounded,
                      size: 14,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                ],
              ),
            ),
            // ملاحظات العميل — غالباً أهم سطر في الطلب، تُعرض حتى سطرين
            // قبل أن يقصّها العرض.
            if (customerNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurface
                      : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.sticky_note_2_outlined,
                      size: 16,
                      color: secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        customerNotes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          height: 1.5,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (attachments.isNotEmpty) ...[
              const SizedBox(height: 10),
              AttachmentsGallery(urls: attachments, height: 70),
            ],
            if (deadline != null) ...[
              const SizedBox(height: 10),
              _RequestDeadline(deadline: deadline!),
            ],
            if ((notice ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.notification_important_outlined,
                      size: 16,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        notice!,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          height: 1.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),

            // فتح الطلب (لعرض التفاصيل وتحديد السعر) أو رفضه.
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.receipt_long_outlined, size: 18),
                    label: Text(
                      primaryLabel ?? (l10n?.providerViewOrder ?? 'عرض الطلب'),
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orangePrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    child: Text(
                      l10n?.reject ?? 'رفض',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.error,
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

/// تنبيه مهلة الإلغاء التلقائي (5 دقائق — قرار العميل) بعدّاد تنازلي مباشر.
/// عند انتهاء العدّاد تختفي رسالة المهلة فوراً (لا تبقى ثابتة)
/// بينما تبقى البطاقة ظاهرة — الإزالة الحقيقية تأتي من الخادم
/// (cron expires) عبر التحديث الفوري Realtime.
class _RequestDeadline extends StatefulWidget {
  final DateTime deadline;

  const _RequestDeadline({required this.deadline});

  @override
  State<_RequestDeadline> createState() => _RequestDeadlineState();
}

class _RequestDeadlineState extends State<_RequestDeadline> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    // ثبّت "الآن" على ساعة الخادم ثم احسب المتبقي — لا على ساعة الجهاز.
    _remaining = _computeRemaining();
    if (_remaining.inSeconds > 0) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _updateRemaining(),
      );
    }
    ServerClock.instance.refresh().then((_) {
      if (mounted) _updateRemaining();
    });
  }

  Duration _computeRemaining() {
    final next = widget.deadline.difference(ServerClock.instance.now);
    return next.inSeconds <= 0 ? Duration.zero : next;
  }

  void _updateRemaining() {
    final next = _computeRemaining();
    if (next.inSeconds <= 0) {
      _timer?.cancel();
    }
    if (mounted) setState(() => _remaining = next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    if (d.inHours > 0) {
      return '${d.inHours}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final expired = _remaining.inSeconds <= 0;
    final l10n = AppLocalizations.of(context);

    // عند انتهاء المهلة تختفي الرسالة فوراً؛ هذه الحالة هي مجرد احتياط أمان.
    if (expired) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.timer_outlined, size: 16, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n?.autoCancelCountdown(_fmt(_remaining)) ??
                  'سيُلغى الطلب تلقائياً خلال 5 دقائق — متبقي ${_fmt(_remaining)}',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
