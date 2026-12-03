import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/order.dart';
import '../../../core/models/order_event.dart';
import '../../../core/widgets/attachments_gallery.dart';
import '../../../core/widgets/auto_cancel_countdown.dart';
import '../../../core/widgets/offer_ack_tile.dart';
import '../../../core/widgets/order_meta_row.dart';
import '../../../l10n/app_localizations.dart';
import '../../provider_home/widgets/order_live_badge.dart';
import '../../provider_home/widgets/order_progress_stepper.dart';
import '../../request_tracking/widgets/order_activity_card.dart';
import '../../request_tracking/widgets/provider_live_eta_card.dart';
import '../../request_tracking/widgets/sos_tracking_panel.dart';

/// بطاقة حالة الطلب النشط في رئيسية المالك: تظهر تلقائياً فقط لطلب أُرسل
/// فعلاً لمزوّد (provider_id مسجّل) وما زال غير نهائي (pending / priced /
/// confirmed) وتختفي عند انتقاله لحالة نهائية (completed / cancelled /
/// rejected_*) أو قبل اختيار المزوّد (الطلب المعلّق بدون مزوّد لا يُعرض —
/// لأن شيئاً لم يُرسل لأحد بعد). تعرض بيانات الطلب مع
/// شريط تقدّم عمودي لمراحل: تم الإرسال ← استجابة المزوّد ← التأكيد ← الإتمام.
/// عند وصول عرض سعر من المزوّد (status == priced) تظهر أزرار «قبول / رفض»
/// داخل البطاقة مباشرة — فلا يضطر العميل لفتح شاشة التتبع لقبول العرض.
class ActiveOrderWidget extends StatefulWidget {
  final Order order;
  final String providerName;
  final VoidCallback? onTap;

  /// أحداث الطلب من `order_events` — تُعرض في بطاقة «آخر الأحداث» الجانبية.
  final List<OrderEvent> events;

  /// قِبل العرض — يُنفَّذ عرضاً في الرئيسية (RPC owner_accept_price).
  final Future<void> Function()? onAccept;

  /// رفض العرض — يُنفَّذ عرضاً في الرئيسية (RPC owner_reject_price).
  final Future<void> Function()? onReject;

  /// إقرار العميل بكلام المزوّد (ملاحظات/صور) — يُسجَّل على الخادم قبل
  /// السماح بالقبول، تماماً كما في شاشة التتبع (RPC
  /// owner_acknowledge_provider_offer). بدونه يبقى زر القبول مقفولاً.
  final Future<void> Function()? onAcknowledge;

  /// اقتراح إغلاق الطلب من البطاقة مباشرة (RPC owner_confirm_order_completion).
  /// الإغلاق نهائي، فيمرّ على تأكيد صريح في الرئيسية قبل تنفيذه.
  final Future<void> Function()? onConfirmCompletion;

  /// «عندي مشكلة» من البطاقة: شكوى إلزامية تُغلق الطلب وتصل للإدارة فقط.
  final Future<void> Function()? onReportProblem;

  const ActiveOrderWidget({
    super.key,
    required this.order,
    this.providerName = '',
    this.onTap,
    this.events = const [],
    this.onAccept,
    this.onReject,
    this.onAcknowledge,
    this.onConfirmCompletion,
    this.onReportProblem,
  });

  @override
  State<ActiveOrderWidget> createState() => _ActiveOrderWidgetState();
}

class _ActiveOrderWidgetState extends State<ActiveOrderWidget> {
  bool _isActing = false;

  Order get order => widget.order;
  String get providerName => widget.providerName;
  VoidCallback? get onTap => widget.onTap;

  Future<void> _run(Future<void> Function()? action) async {
    if (action == null || _isActing) return;
    setState(() => _isActing = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final isSos = order.isSos;
    // بطاقة الطلب العادي تلبس لون المجال الذي اختاره العميل، والنجدة تبقى
    // بهويتها الزرقاء.
    final accent = isSos
        ? AppColors.sosBlue
        : AppColors.serviceAccent(order.serviceTypeId);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final ownerStepLabels = [
      l10n?.ownerStepSent ?? 'تم الإرسال',
      l10n?.ownerStepProviderResponse ?? 'استجابة المزوّد',
      l10n?.stepConfirmation ?? 'التأكيد',
      l10n?.stepCompletion ?? 'الإتمام',
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
                blurRadius: 20,
                spreadRadius: -6,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OrderMetaRow(
                gap: 10,
                badge: _statusPill(l10n),
                // كرة ملوّنة + توقيت حيّ: تصفرّ بالانتظار وتخضرّ عند التأكيد،
                // وتتحرّك وحدها في البطاقة (صدى للانتظار وتوهّج للتأكيد).
                middle: OrderLiveBadge(
                  createdAt: order.createdAt,
                  dotColor: _liveDotColor,
                  animate: true,
                ),
                trailing: Icon(
                  // سهم اتجاهي: يشير نحو جهة القراءة — يسار في العربي (RTL)
                  // ويمين في الإنجليزي، بنفس نمط بانر S.O.S.
                  Localizations.localeOf(context).languageCode == 'ar'
                      ? Icons.arrow_back_ios_rounded
                      : Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: secondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isSos ? _sosTitle(l10n) : order.carDisplayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: primary,
                ),
              ),
              if (isSos)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.health_and_safety_rounded,
                        size: 14,
                        color: AppColors.sosBlue,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n?.sosScreenTitle ?? 'نجدة فورية',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.sosBlue,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '· ${order.carDisplayName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            color: secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (providerName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${l10n?.providerLabel ?? 'المزود:'} $providerName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: secondary,
                    ),
                  ),
                ),
              if (order.offeredPrice != null) ...[
                const SizedBox(height: 12),
                _buildOfferBanner(context, isDark),
                _buildProviderResponse(context, isDark),
              ],
              // صاحب الكرة الآن — يمنع إحساس «الطلب معلّق» بلا سبب:
              //   pending   → بانتظار رد المزوّد (ومهلته إن كانت تلقائية)
              //   confirmed → بانتظار المزوّد لإتمام الطلب
              if (!isSos) _buildWaitingLine(context, isDark),
              // المسافة اللحظية ووقت وصول المزوّد — أثناء التنقل فقط، ومن
              // مصدر حيّ يكتبه المزوّد. لا يرسم شيئاً قبل أول تحديث.
              if (order.status == OrderStatus.confirmed) ...[
                const SizedBox(height: 10),
                ProviderLiveEtaCard(
                  orderId: order.id,
                  destinationLat: order.latitude,
                  destinationLng: order.longitude,
                  accent: accent,
                  confirmedAt: order.updatedAt,
                  providerEtaMinutes: order.etaMinutes,
                  compact: true,
                ),
              ],
              if (isSos) ...[
                const SizedBox(height: 16),
                // نداء النجدة بثلاث خطوات فقط: لا سعر ولا تأكيد يدوي.
                SosSteps(
                  accepted: order.status == OrderStatus.confirmed,
                  completed: order.status == OrderStatus.completed,
                  failed: false,
                  onGradient: false,
                ),
              ] else ...[
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                const SizedBox(height: 14),
                // الشريط العمودي على جهة، وبطاقة «آخر الأحداث» تملأ الفراغ
                // بجانبه بدل تركه خالياً.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: OrderActivityCard(
                        order: order,
                        events: widget.events,
                        accent: accent,
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 138,
                      child: OrderProgressStepper(
                        status: order.status,
                        direction: Axis.vertical,
                        labels: ownerStepLabels,
                        animate: true,
                        accent: accent,
                      ),
                    ),
                  ],
                ),
              ],
              // أزرار القبول/الرفض في أسفل البطاقة تماماً (بنفس نمط زر
              // «إتمام الطلب» عند المزوّد) — تظهر فور وصول عرض السعر بدون
              // دخول شاشة التتبع، وتختفي بعد القرار عبر التحديث الحي.
              // القبول مقفول حتى يُقرّ العميل بما أرسله المزوّد (نفس عقد
              // شاشة التتبع والـRPC: OFFER_NOT_ACKNOWLEDGED).
              if (order.status == OrderStatus.priced) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: ElevatedButton(
                        onPressed: _isActing || !_ackSatisfied
                            ? null
                            : () => _run(widget.onAccept),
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
                          l10n?.acceptOffer ?? 'قبول العرض',
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: 2,
                      child: TextButton(
                        onPressed: _isActing ? null : () => _run(widget.onReject),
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
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              // المزوّد أتمّ الخدمة والكرة في ملعب العميل: التأكيد أو البلاغ
              // من البطاقة نفسها — بنفس نمط قبول/رفض العرض، فلا يُجبر على
              // فتح شاشة التتبع لإغلاق الطلب.
              if (order.status == OrderStatus.awaitingCompletion) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: ElevatedButton.icon(
                        onPressed: _isActing
                            ? null
                            : () => _run(widget.onConfirmCompletion),
                        icon: const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                        ),
                        label: Text(
                          l10n?.completionChoiceGood ?? 'تمّت بشكل مرضي',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: _isActing
                            ? null
                            : () => _run(widget.onReportProblem),
                        icon: const Icon(Icons.flag_outlined, size: 17),
                        label: Text(
                          l10n?.completionChoiceProblem ?? 'عندي مشكلة',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: BorderSide(
                            color: AppColors.error.withValues(alpha: 0.5),
                          ),
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// هل أرسل المزوّد ما يستوجب إقراراً صريحاً (ملاحظات أو صور)؟
  bool get _offerNeedsAck =>
      (order.providerNotes?.trim().isNotEmpty ?? false) ||
      (order.providerAttachments ?? const []).any(
        (url) => url.trim().isNotEmpty,
      );

  bool get _offerAcknowledged => order.ownerOfferConsentAt != null;

  /// القبول مسموح فقط بعد الإقرار — أو حين لا يوجد ما يُقرّ به أصلاً.
  bool get _ackSatisfied => !_offerNeedsAck || _offerAcknowledged;

  /// سطر «مين صاحب الكرة الآن»: يوضّح أن الطلب ليس معلّقاً بلا سبب، ويضع
  /// حدّاً زمنياً واضحاً حين تكون المهلة تلقائية. القرار عند العميل (priced)
  /// لا يظهر هنا — البانر والأزرار يقولان ذلك بنفسهما.
  Widget _buildWaitingLine(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (order.status == OrderStatus.pending) {
      final deadline = order.respondDeadline;
      if (order.autoCancel && deadline != null) {
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: AutoCancelCountdown(
            deadline: deadline,
            startedAt: order.createdAt,
          ),
        );
      }
      // النص موجود أصلاً في بطاقة «آخر الأحداث» — نضيف فقط الحدّ الزمني.
      return const SizedBox.shrink();
    }

    if (order.status == OrderStatus.confirmed) {
      return _waitingRow(
        secondary,
        l10n?.waitingProviderCompletion ?? 'بانتظار المزوّد لإتمام الطلب',
        hint:
            l10n?.waitingProviderCompletionHint ??
            'تتابع موقعه ووصوله من شاشة الطلب',
      );
    }

    // المزوّد أتمّ الخدمة والكرة الآن في ملعب العميل: التأكيد أو البلاغ.
    if (order.status == OrderStatus.awaitingCompletion) {
      return _waitingRow(
        secondary,
        l10n?.waitingOwnerClosure ?? 'المزوّد أتمّ الخدمة — محتاج تأكيدك',
        hint:
            l10n?.waitingOwnerClosureHint ??
            'أكّد الإغلاق أو بلّغ عن مشكلة من شاشة الطلب',
      );
    }

    return const SizedBox.shrink();
  }

  Widget _waitingRow(Color secondary, String title, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.hourglass_top_rounded, size: 15, color: secondary),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: secondary,
                  ),
                ),
                if (hint != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      height: 1.35,
                      color: secondary.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ملاحظات وصور المزوّد كما وصلت مع عرض السعر — تظهر في البطاقة نفسها
  /// وليست حبيسة شاشة التفاصيل، بتباين واضح وخلفية مرتفعة عن البطاقة.
  /// ومعها سطر إقرار صريح: القبول يعني الموافقة على ما أرسله المزوّد.
  Widget _buildProviderResponse(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final notes = order.providerNotes?.trim() ?? '';
    final photos = (order.providerAttachments ?? const [])
        .where((url) => url.trim().isNotEmpty)
        .toList();
    if (notes.isEmpty && photos.isEmpty) return const SizedBox.shrink();

    final accent = order.isSos
        ? AppColors.sosBlue
        : AppColors.serviceAccent(order.serviceTypeId);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (notes.isNotEmpty) ...[
            Row(
              children: [
                Icon(Icons.notes_rounded, size: 14, color: accent),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    l10n?.providerNotesLabel ?? 'ملاحظات المزوّد',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              notes,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13.5,
                height: 1.55,
                color: primary,
              ),
            ),
          ],
          if (photos.isNotEmpty) ...[
            if (notes.isNotEmpty) const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.photo_library_outlined, size: 14, color: accent),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    l10n?.providerPhotosLabel ?? 'صور أرسلها المزوّد',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AttachmentsGallery(urls: photos, height: 88),
          ],
          // إقرار صريح بكلام المزوّد: زر يضغطه العميل بنفسه ويُسجَّل على
          // الخادم، وزر القبول لا يُفتح قبله. نفس عنصر شاشة التتبع.
          if (order.status == OrderStatus.priced) ...[
            const SizedBox(height: 10),
            OfferAckTile(
              acknowledged: _offerAcknowledged,
              isDark: isDark,
              onTap: _isActing ? null : () => _run(widget.onAcknowledge),
            ),
          ],
        ],
      ),
    );
  }

  /// كبسولة الحالة — بلا أيقونة داخلها حتى لا يُقتطع نص الحالة الطويل.
  Widget _statusPill(AppLocalizations? l10n) {
    final color = _statusColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        order.statusLabel(l10n),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  /// عنوان بطاقة النجدة: المشكلة التي اختارها العميل، أو اسم الخدمة.
  String _sosTitle(AppLocalizations? l10n) {
    final problem = order.notes?.trim();
    if (problem != null && problem.isNotEmpty) return problem;
    return l10n?.sosScreenTitle ?? 'نجدة فورية';
  }

  /// بانر عرض السعر — يوضّح أن المزوّد هو من قدّم هذا السعر (وليست فقط
  /// قيمةً معلّقة في الهواء): بالتدرّج البرتقالي حال انتظار القرار،
  /// وبالأخضر بعد تأكيد السعر المتفق عليه.
  Widget _buildOfferBanner(BuildContext context, bool isDark) {
    final isPending = order.status == OrderStatus.priced;
    final accent = isPending
        ? AppColors.serviceAccent(order.serviceTypeId)
        : AppColors.success;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final l10n = AppLocalizations.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.16),
            accent.withValues(alpha: 0.04),
          ],
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPending ? Icons.request_quote_rounded : Icons.verified_rounded,
              color: accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPending
                      ? (l10n?.providerRespondedWithOffer ??
                          'ردّ المزوّد على طلبك بعرض سعر')
                      : (l10n?.agreedPrice ?? 'السعر المُتفق عليه'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    color: textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${order.offeredPrice!.toStringAsFixed(0)} ${order.currency}',
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color get _statusColor {
    // نداء النجدة أزرق في انتظاره وأخضر لحظة التأكيد — نفس هوية الشاشة.
    if (order.isSos) {
      switch (order.status) {
        case OrderStatus.pending:
        case OrderStatus.priced:
          return AppColors.sosBlue;
        case OrderStatus.confirmed:
        case OrderStatus.awaitingCompletion:
        case OrderStatus.completed:
          return AppColors.success;
        case OrderStatus.rejectedByProvider:
        case OrderStatus.rejectedByOwner:
        case OrderStatus.cancelled:
          return AppColors.error;
      }
    }
    switch (order.status) {
      case OrderStatus.pending:
        return AppColors.warning;
      case OrderStatus.priced:
        // لون المجال نفسه: البطاقة تتحوّل لهوية الخدمة المختارة.
        return AppColors.serviceAccent(order.serviceTypeId);
      case OrderStatus.confirmed:
        return AppColors.success;
      case OrderStatus.awaitingCompletion:
        return AppColors.warning;
      case OrderStatus.rejectedByProvider:
      case OrderStatus.rejectedByOwner:
      case OrderStatus.cancelled:
        return AppColors.error;
      case OrderStatus.completed:
        return AppColors.success;
    }
  }

  /// لون الكرة الحيّة: أصفر (انتظار) للطلبات المنتظرة، وأخضر لحظة وصول
  /// الطلب لمرحلة التأكيد (الخطوة قبل الإتمام من المزوّد) أو اكتماله.
  Color get _liveDotColor {
    switch (order.status) {
      case OrderStatus.confirmed:
      case OrderStatus.completed:
        return AppColors.success;
      case OrderStatus.awaitingCompletion:
        return AppColors.warning;
      case OrderStatus.rejectedByProvider:
      case OrderStatus.rejectedByOwner:
      case OrderStatus.cancelled:
        return AppColors.error;
      case OrderStatus.pending:
      case OrderStatus.priced:
        return AppColors.warning;
    }
  }
}