import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/models/price_revision.dart';
import '../../../core/services/app_messenger.dart';
import '../../../l10n/app_localizations.dart';
import '../../price_revision/price_revision_params.dart';
import '../../price_revision/widgets/owner_price_revision_card.dart';
import '../../request_tracking/offer_rejection_params.dart';
import '../../request_tracking/widgets/reject_offer_sheet.dart';

/// بطاقة تعديل السعر في الرئيسية (بند 28): تظهر فور وصول إشعار
/// `price_change_request` — أو عند فتح التطبيق — ما دامت المراجعة معلّقة،
/// فيقرر العميل موافقة/رفض دون فتح شاشة التتبع. نفس بطاقة التتبع تُعاد
/// استخدامها هنا حتى يبقى القرار واحداً في الشكل والمنطق.
class PendingPriceRevisionCard extends StatefulWidget {
  final String orderId;
  final String currency;

  /// يزيد عند وصول إشعار تعديل سعر أو عند العودة للمقدمة، فيُعاد قراءة
  /// المراجعة. لا علاقة له بالرسم: البطاقة تخفي نفسها حين لا مراجعة معلّقة.
  final int refreshTick;

  const PendingPriceRevisionCard({
    super.key,
    required this.orderId,
    required this.currency,
    this.refreshTick = 0,
  });

  @override
  State<PendingPriceRevisionCard> createState() =>
      _PendingPriceRevisionCardState();
}

class _PendingPriceRevisionCardState extends State<PendingPriceRevisionCard> {
  final SupabaseClient _client = Supabase.instance.client;

  PriceRevision? _revision;
  bool _loading = false;
  bool _acting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant PendingPriceRevisionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick ||
        oldWidget.orderId != widget.orderId) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final res = await _client.rpc(
        'get_order_price_revision',
        params: buildGetOrderPriceRevisionParams(orderId: widget.orderId),
      );
      final revision = PriceRevision.fromRpcResult(res);
      if (mounted) setState(() => _revision = revision);
    } catch (_) {
      // صامت — لا نُظهر خطأ على الرئيسية لأجل بطاقة اختيارية.
    } finally {
      _loading = false;
    }
  }

  Future<void> _respond({required bool approve}) async {
    final revision = _revision;
    if (revision == null || _acting) return;
    final l10n = AppLocalizations.of(context);

    RejectOfferSelection? selection;
    if (!approve) {
      selection = await showRejectOfferSheet(
        context,
        title: l10n?.priceRevisionReject ?? 'رفض السعر الجديد',
        body:
            l10n?.priceRevisionRejectedHint ??
            'رفضت السعر الجديد — المزوّد يختار بين الإكمال بالسعر الأصلي أو الانسحاب.',
      );
      if (selection == null || !mounted) return;
    }

    setState(() => _acting = true);
    try {
      await _client.rpc(
        'owner_respond_price_change',
        params: buildOwnerRespondPriceChangeParams(
          revisionId: revision.id,
          approve: approve,
        ),
      );
      if (!approve && selection != null && selection.hasReason) {
        unawaited(_recordRejection(selection));
      }
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        approve
            ? (l10n?.priceRevisionApprovedHint ??
                'وافقت على السعر الجديد، والطلب مستمر.')
            : (l10n?.priceRevisionRejectedHint ??
                'رفضت السعر الجديد — المزوّد يختار بين الإكمال بالسعر الأصلي أو الانسحاب.'),
        background: approve ? AppColors.success : AppColors.warning,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  /// سبب الرفض اختياري ويُسجَّل بعد نجاح الرفض: فشله لا يغيّر القرار.
  Future<void> _recordRejection(RejectOfferSelection selection) async {
    try {
      await _client.rpc(
        'record_offer_rejection',
        params: buildRecordOfferRejectionParams(
          orderId: widget.orderId,
          kind: 'revision',
          reasonCode: selection.reasonCode,
          note: selection.note,
        ),
      );
    } catch (_) {
      // لا شيء — الرفض قائم بلا هذا الصف.
    }
  }

  @override
  Widget build(BuildContext context) {
    final revision = _revision;
    if (revision == null || !revision.isPending) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: OwnerPriceRevisionCard(
        revision: revision,
        currency: widget.currency,
        isActing: _acting,
        onApprove: () => _respond(approve: true),
        onReject: () => _respond(approve: false),
      ),
    );
  }
}
