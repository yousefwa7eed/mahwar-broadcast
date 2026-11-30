import '../../orders/widgets/order_contact_card.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/order.dart';
import '../../../core/models/price_revision.dart';
import '../../../core/widgets/attachments_gallery.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/navigate_to_customer_card.dart';
import '../../../core/widgets/order_meta_row.dart';
import '../../../core/widgets/tracking_state_line.dart';
import '../../../l10n/app_localizations.dart';
import '../../request_tracking/widgets/order_rejection_reason_card.dart';
import 'order_live_badge.dart';
import 'order_progress_stepper.dart';

/// بطاقة الطلب النشط في لوحة تحكم المزوّد (مرحلة عرض السعر أو التأكيد).
/// تعرض بيانات العميل والسيارة والموقع، مع شريط تقدّم المراحل
/// (الاسناد ← عرض السعر ← التأكيد ← الإتمام)، وزر إتمام الطلب عند التأكيد.
class ActiveOrderCard extends StatelessWidget {
  final String customerName;
  final String carMake;
  final String carModel;
  final int carYear;
  final String? brandId;
  final String? carTrim;
  final String? carColor;
  final String? carPlate;
  final String issueType;
  final String address;
  final List<String> attachments;
  final String orderId;
  final OrderStatus status;
  final String statusLabel;
  final double? offeredPrice;
  final double? latitude;
  final double? longitude;
  final DateTime? createdAt;
  final VoidCallback? onComplete;
  final VoidCallback? onLocationTap;

  /// مضى أكثر من ساعة على إرسال طلب الإغلاق دون رد العميل — يظهر خيار الشكوى.
  final bool completionOverdue;
  final VoidCallback? onStallComplaint;

  /// سجل تعديل السعر لهذا الطلب إن وُجد (مراجعة واحدة لكل طلب).
  final PriceRevision? revision;
  final VoidCallback? onRequestPriceChange;

  /// اختيار المزوّد بعد رفض العميل: 'continue' أو 'withdraw'.
  final ValueChanged<String>? onRevisionDecision;

  const ActiveOrderCard({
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
    required this.address,
    this.attachments = const [],
    this.orderId = '',
    required this.status,
    required this.statusLabel,
    this.offeredPrice,
    this.latitude,
    this.longitude,
    this.createdAt,
    this.onComplete,
    this.onLocationTap,
    this.completionOverdue = false,
    this.onStallComplaint,
    this.revision,
    this.onRequestPriceChange,
    this.onRevisionDecision,
  });

  String _carDetails() => [
        if (carTrim != null && carTrim!.trim().isNotEmpty) carTrim!,
        if (carColor != null && carColor!.trim().isNotEmpty) carColor!,
        if (carPlate != null && carPlate!.trim().isNotEmpty) carPlate!,
      ].join(' · ');

  Color get _statusColor {
    switch (status) {
      case OrderStatus.pending:
        return AppColors.warning;
      case OrderStatus.priced:
        return AppColors.orangePrimary;
      case OrderStatus.confirmed:
      case OrderStatus.completed:
        return AppColors.success;
      case OrderStatus.awaitingCompletion:
        return AppColors.warning;
      case OrderStatus.rejectedByProvider:
      case OrderStatus.rejectedByOwner:
      case OrderStatus.cancelled:
        return AppColors.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final customerDisplayName = customerName.isEmpty
        ? (l10n?.notificationCustomerFallback ?? 'العميل')
        : customerName;
    final carDetails = _carDetails();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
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
          // Status chip + offered price
          OrderMetaRow(
            gap: 8,
            badge: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _statusColor,
                ),
              ),
            ),
            // دائرة خضراء + مدة الطلب — توحي أن الطلب جديد وحالي.
            middle: OrderLiveBadge(
              createdAt: createdAt,
              dotColor: AppColors.success,
            ),
            trailing: offeredPrice == null
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.price_change_rounded,
                        size: 16,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${offeredPrice!.toStringAsFixed(0)} ${l10n?.egp ?? 'ج.م'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.orangePrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),

          // Customer name
          Row(
            children: [
              const Icon(Icons.person_outline_rounded, size: 20, color: AppColors.orangePrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  customerDisplayName,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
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
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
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

          // Service type
          Row(
            children: [
              const Icon(Icons.build_outlined, size: 16, color: AppColors.orangePrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  issueType,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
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
                Icon(Icons.place_outlined, size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    address.isEmpty ? (l10n?.locationUnavailable ?? 'الموقع غير متاح') : address,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onLocationTap != null)
                  Icon(
                    Icons.open_in_full_rounded,
                    size: 14,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
              ],
            ),
          ),
          if (attachments.isNotEmpty) ...[
            const SizedBox(height: 10),
            AttachmentsGallery(urls: attachments, height: 70),
          ],
          if (orderId.isNotEmpty) ...[
            const SizedBox(height: 10),
            OrderContactCard(orderId: orderId, status: status.name),
          ],

          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // Progress stepper
          OrderProgressStepper(status: status),
          const SizedBox(height: 14),

          // العميل قبل السعر ⇒ على المزوّد أن يتحرك نحوه. نقترح فتح الاتجاهات
          // مباشرة بدل تنفيذ الرحلة يدويًا من العنوان المكتوب.
          if (status == OrderStatus.confirmed &&
              latitude != null &&
              longitude != null) ...[
            NavigateToCustomerCard(
              latitude: latitude!,
              longitude: longitude!,
            ),
            const SizedBox(height: 14),
          ],

          // Footer action
          _buildFooter(context, isDark),
        ],
      ),
    );
  }

  Widget _revisionNotice({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    switch (status) {
      case OrderStatus.confirmed:
        // المراجعة المعلّقة تمنع الإكمال خادمياً، فلا نعرض زرّاً ميتاً:
        // نعرض الحالة، وبعد الرفض نعرض خيارَي المزوّد بدل الإكمال.
        if (revision?.isPending == true) {
          return _revisionNotice(
            icon: Icons.hourglass_top_rounded,
            color: AppColors.orangePrimary,
            text: l10n?.priceChangePendingHint ??
                'طلبت تعديل السعر — بانتظار رد العميل',
          );
        }
        if (revision?.awaitsProviderDecision == true) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _revisionNotice(
                icon: Icons.error_outline_rounded,
                color: AppColors.error,
                text: l10n?.priceChangeRejectedTitle ??
                    'رفض العميل السعر الجديد',
              ),
              // إن كتب العميل سببًا للرفض يظهر هنا، وإلا لا يضيف شيئًا.
              OrderRejectionReasonCard(orderId: orderId, kind: 'revision'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: onRevisionDecision == null
                          ? null
                          : () => onRevisionDecision!(
                              RevisionChoice.continueOriginal,
                            ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        l10n?.priceChangeContinueOriginal ??
                            'أكمل بالسعر الأصلي',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onRevisionDecision == null
                          ? null
                          : () => onRevisionDecision!(RevisionChoice.withdraw),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        l10n?.priceChangeWithdraw ?? 'انسحب من الطلب',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // شرط مُعلن قبل الإتمام: الاتصال والموقع هما ما يجعل الإتمام
            // ممكناً، وبلا موقعٍ يطول الصمت يتحوّل الطلب لتحذير عند العميل.
            _revisionNotice(
              icon: Icons.wifi_tethering_rounded,
              color: AppColors.orangePrimary,
              text:
                  l10n?.providerStayOnlineNotice ??
                  'لازم تفضل متصل والموقع شغال — لو انقطع موقعك 7 دقايق، العميل بيتنبّه، وبعد 15 دقيقة يقدر يلغي الطلب.',
            ),
            // حكم الخادم على حركة المزوّد (يقترب/واقف/مبتعد) — يُحسب من مسار
            // نقاط الموقع الفعلي، لا من نقطتين على الجهاز.
            if (orderId.isNotEmpty) TrackingStateLine(orderId: orderId, forProvider: true),
            // على iOS لا يكفي «أثناء الاستخدام»: من دونه يتوقف المشاركة فور
            // خروج التطبيق للخلفية. سطر هادئ واحد، وليس بانراً دائماً.
            if (defaultTargetPlatform == TargetPlatform.iOS) ...[
              const SizedBox(height: 6),
              Text(
                l10n?.providerIosAlwaysLocationHint ??
                    'على آيفون: من إعدادات الموقع اختار «دائماً» عشان الموقع يفضل شغال والتطبيق في الخلفية.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  height: 1.5,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: onComplete,
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: Text(
                l10n?.completeOrder ?? 'إتمام الطلب',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                foregroundColor: Colors.white,
              ),
            ),
            if (revision == null && onRequestPriceChange != null) ...[
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: onRequestPriceChange,
                icon: const Icon(Icons.price_change_rounded, size: 18),
                label: Text(
                  l10n?.priceChangeRequest ?? 'طلب تعديل السعر',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        );
      case OrderStatus.awaitingCompletion:
        // الإغلاق ثنائي الطرف: المزوّد أتمّ، والطلب بيد العميل. الإغلاق في
        // مصلحة المزوّد (بتتحسب له)، فالسطر يدفعه يتابع بنفسه؛ وبعد ساعة
        // صمت يظهر خيار الشكوى للإدارة.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _revisionNotice(
              icon: Icons.hourglass_top_rounded,
              color: AppColors.warning,
              text: l10n?.providerAwaitingClosureBody ??
                  'الطلب قفلته في إيد العميل. تابعه لحد ما يأكّد الإغلاق — بعد الإغلاق العملية بتتحسب لك.',
            ),
            if (completionOverdue && onStallComplaint != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onStallComplaint,
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: Text(
                  l10n?.providerStallComplaint ??
                      'العميل مش بيرد — قدّم شكوى',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ],
          ],
        );
      case OrderStatus.pending:
      case OrderStatus.priced:
      default:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.orangePrimary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppColors.orangePrimary.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, size: 18, color: AppColors.orangePrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  status == OrderStatus.pending
                      ? (l10n?.waitingYourResponse ?? 'بانتظار ردّك على الطلب')
                      : (l10n?.waitingCustomerConfirmation ??
                          'بانتظار تأكيد العميل للعرض'),
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.orangePrimary,
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }
}
