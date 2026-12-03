import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/attachments_gallery.dart';
import '../../../core/widgets/auto_cancel_countdown.dart';
import '../../../l10n/app_localizations.dart';
import '../driver_orders_data.dart';

/// بطاقة عرض الإسناد للسواق: الخدمة والعربية والموقع، عدّاد الدقيقتين،
/// والقبول/الرفض. السعر يُكتب هنا فقط في وضع تسعير السائق؛ في وضع تسعير
/// المؤسسة يظهر سعر المدير ويُقبل كما هو.
class DriverOfferCard extends StatefulWidget {
  final DriverOffer offer;
  final bool isDark;

  /// عملية جارية على هذا العرض (قبول/رفض) — تُعطّل الأزرار.
  final bool busy;

  final void Function({double? price, int? etaMinutes}) onAccept;
  final void Function(String reason) onReject;

  const DriverOfferCard({
    super.key,
    required this.offer,
    required this.isDark,
    required this.busy,
    required this.onAccept,
    required this.onReject,
  });

  @override
  State<DriverOfferCard> createState() => _DriverOfferCardState();
}

class _DriverOfferCardState extends State<DriverOfferCard> {
  final TextEditingController _price = TextEditingController();
  final TextEditingController _eta = TextEditingController();
  String? _priceError;
  String? _etaError;

  @override
  void dispose() {
    _price.dispose();
    _eta.dispose();
    super.dispose();
  }

  void _submitDriverPricing() {
    final l10n = AppLocalizations.of(context);
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    final eta = int.tryParse(_eta.text.trim());
    setState(() {
      _priceError = (price == null || price <= 0)
          ? (l10n?.driverOfferPriceInvalid ??
                'اكتب سعر صحيح أكبر من صفر.')
          : null;
      _etaError = (eta == null || eta < 1 || eta > 180)
          ? (l10n?.driverOfferEtaInvalid ??
                'اكتب وقت وصول صحيح (من 1 إلى 180 دقيقة).')
          : null;
    });
    if (_priceError != null || _etaError != null) return;
    widget.onAccept(price: price, etaMinutes: eta);
  }

  Future<void> _reject() async {
    final l10n = AppLocalizations.of(context);
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _RejectSheet(l10n: l10n),
    );
    if (reason == null || !mounted) return;
    widget.onReject(reason);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;
    final offer = widget.offer;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final car = offer.carDisplay;
    final plate = (offer.carPlate ?? '').trim();
    final color = (offer.carColor ?? '').trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.orangePrimary.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.orangePrimary.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.orangePrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  offer.isManual
                      ? (l10n?.driverOfferBadgeManual ??
                            'إسناد من المؤسسة')
                      : (l10n?.driverOfferBadgeAuto ?? 'توزيع تلقائي'),
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.orangePrimary,
                  ),
                ),
              ),
              const Spacer(),
              if ((offer.unitLabel ?? '').isNotEmpty)
                Text(
                  offer.unitLabel!,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: secondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            offer.serviceName.isEmpty
                ? (l10n?.driverOfferTitleFallback ?? 'طلب خدمة')
                : offer.serviceName,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
          if ((offer.workshopName ?? '').isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              offer.workshopName!,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: secondary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (car.isNotEmpty)
            _line(
              Icons.directions_car_outlined,
              [car, if (color.isNotEmpty) color, if (plate.isNotEmpty) plate]
                  .join(' · '),
              secondary,
            ),
          if ((offer.addressText ?? '').isNotEmpty)
            _line(Icons.place_outlined, offer.addressText!, secondary),
          if ((offer.notes ?? '').isNotEmpty)
            _line(Icons.sticky_note_2_outlined, offer.notes!, secondary),
          if (offer.attachments.isNotEmpty) ...[
            const SizedBox(height: 8),
            AttachmentsGallery(urls: offer.attachments, height: 70),
          ],
          const SizedBox(height: 12),
          if (offer.expiresAt != null)
            AutoCancelCountdown(
              deadline: offer.expiresAt!,
              startedAt: offer.startedAt,
            ),
          const SizedBox(height: 12),
          if (offer.isOrgPricing)
            _orgPricingBlock(l10n, secondary),
          if (!offer.isOrgPricing) _driverPricingBlock(l10n, secondary),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: widget.busy
                      ? null
                      : (offer.isOrgPricing
                            ? () => widget.onAccept()
                            : _submitDriverPricing),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orangePrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    offer.isOrgPricing
                        ? (l10n?.driverOfferAcceptAtOrgPrice ??
                              'قبول بالسعر المحدد')
                        : (l10n?.driverOfferSubmit ??
                              'قبول وإرسال السعر'),
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.busy ? null : _reject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    l10n?.driverOfferReject ?? 'رفض',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                height: 1.5,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _orgPricingBlock(AppLocalizations? l10n, Color secondary) {
    final offer = widget.offer;
    final price = offer.orgPrice;
    final eta = offer.orgEtaMinutes;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.orangePrimary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (price != null)
            Text(
              l10n?.driverOfferOrgPriceLine(
                    price.toStringAsFixed(0),
                    l10n.egp,
                    eta ?? 0,
                  ) ??
                  'سعر المؤسسة: ${price.toStringAsFixed(0)} ج.م · الوصول ${eta ?? 0} دقيقة',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: secondary,
              ),
            ),
          if ((offer.orgNotes ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              offer.orgNotes!,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                height: 1.5,
                color: secondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _driverPricingBlock(AppLocalizations? l10n, Color secondary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.driverOfferDriverModeHint ??
              'أنت اللي بتحدد السعر ووقت الوصول — اكتبهم وابعت.',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            height: 1.5,
            color: secondary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: l10n?.driverOfferPriceLabel ?? 'سعرك (ج.م)',
                  errorText: _priceError,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _eta,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText:
                      l10n?.driverOfferEtaLabel ?? 'وقت الوصول (دقيقة)',
                  errorText: _etaError,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RejectSheet extends StatefulWidget {
  final AppLocalizations? l10n;

  const _RejectSheet({required this.l10n});

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n?.driverOfferRejectReasonTitle ?? 'سبب الرفض (اختياري)',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _reason,
            maxLines: 2,
            maxLength: 200,
            decoration: InputDecoration(
              hintText:
                  l10n?.driverOfferRejectReasonHint ??
                  'مثال: بعيد عني، أو العربية مش جاهزة',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 6),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              l10n?.driverOfferRejectConfirm ?? 'تأكيد الرفض',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
