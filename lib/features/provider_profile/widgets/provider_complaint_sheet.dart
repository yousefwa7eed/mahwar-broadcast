import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/profile_cubit.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/models/provider_details.dart';
import '../../../core/widgets/support_ticket_params.dart';
import '../../../l10n/app_localizations.dart';

/// تذكرة شكوى مخصّصة ضد مزوّد خدمة — تُفتح من بند «تقديم شكوى» في ملفه العام.
///
/// تختلف عن ديالوج الدعم العام (ظرف الرسالة): هنا التصميم تذكرة مثقّبة بختم
/// «شكوى»، والأسباب مقترحة جاهزة، والرسالة تصل لفريق الدعم بصياغة سردية كاملة:
/// «قدّم العميل … شكوى ضد المزوّد … — السبب… — التفاصيل…»، بدل نص حر بلا سياق.
Future<bool?> showProviderComplaintSheet(
  BuildContext context, {
  required ProviderDetails provider,
  List<String> serviceLabels = const [],
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        ProviderComplaintSheet(provider: provider, serviceLabels: serviceLabels),
  );
}

class ProviderComplaintSheet extends StatefulWidget {
  const ProviderComplaintSheet({
    super.key,
    required this.provider,
    this.serviceLabels = const [],
  });

  final ProviderDetails provider;
  final List<String> serviceLabels;

  /// الحد الأدنى للتفاصيل: أقل من كده الشكوى تبقى بلا معلومات قابلة للمراجعة.
  static const int minDetailsLength = 15;
  static const int maxDetailsLength = 2000;

  @override
  State<ProviderComplaintSheet> createState() => _ProviderComplaintSheetState();
}

class _ProviderComplaintSheetState extends State<ProviderComplaintSheet> {
  /// بصمة اللون القاتم الموحّدة (نفس عائلة الكارت العلوي) — الأسود/الأبيض
  /// بدل البرتقالي، فالبرتقالي محجوز لزر إرسال الطلب وحده.
  static const Color _ink = Color(0xFF17171B);

  static const List<String> _reasonValues = [
    'no_show',
    'overcharge',
    'behavior',
    'poor_service',
    'refused',
    'safety',
    'other',
  ];

  final _detailsController = TextEditingController();

  String? _reason;
  bool _showReasonError = false;
  String? _detailsError;
  bool _isSending = false;
  String? _error;
  String? _ticketId;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  String _reasonLabel(String value, AppLocalizations? l10n) {
    switch (value) {
      case 'no_show':
        return l10n?.complaintReasonNoShow ?? 'تأخر أو لم يحضر';
      case 'overcharge':
        return l10n?.complaintReasonOvercharge ?? 'طلب مبلغ أكبر من المتفق عليه';
      case 'behavior':
        return l10n?.complaintReasonBehavior ?? 'سلوك غير لائق';
      case 'poor_service':
        return l10n?.complaintReasonPoorService ?? 'خدمة سيئة أو غير مكتملة';
      case 'refused':
        return l10n?.complaintReasonRefused ?? 'رفض إكمال الخدمة';
      case 'safety':
        return l10n?.complaintReasonSafety ?? 'مشكلة في السلامة أو سيارة الخدمة';
      default:
        return l10n?.complaintReasonOther ?? 'سبب آخر';
    }
  }

  String _shortProviderId() {
    final id = widget.provider.providerId;
    return id.length >= 8 ? id.substring(0, 8) : id;
  }

  String _shortName(String name) {
    final trimmed = name.trim();
    if (trimmed.length <= 60) return trimmed;
    return '${trimmed.substring(0, 60)}…';
  }

  /// نص التذكرة كما يصل لفريق الدعم (البريد واللوحة): سرد كامل يبدأ بمن قدّم
  /// الشكوى ضد من، ثم السبب المختار، ثم التفاصيل، ثم مرجع المزوّد.
  String _buildTicketBody({
    required String actor,
    required String clientName,
    required String reasonLabel,
    required String details,
  }) {
    final who = clientName.isEmpty ? actor : '$actor $clientName';
    final service = widget.serviceLabels.isEmpty
        ? ''
        : widget.serviceLabels.first;
    final buffer = StringBuffer()
      ..writeln('قدّم $who شكوى ضد المزوّد ${widget.provider.fullName}.')
      ..writeln()
      ..writeln('سبب الشكوى: $reasonLabel');
    if (service.isNotEmpty) {
      buffer.writeln('المجال: $service');
    }
    buffer
      ..writeln('رقم المزوّد: ${_shortProviderId()}')
      ..writeln()
      ..writeln('تفاصيل الشكوى:')
      ..write(details);
    return buffer.toString();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final reason = _reason;
    final details = _detailsController.text.trim();
    final reasonMissing = reason == null;
    final detailsShort =
        details.length < ProviderComplaintSheet.minDetailsLength;

    if (reasonMissing || detailsShort) {
      setState(() {
        _showReasonError = reasonMissing;
        _detailsError = detailsShort
            ? (l10n?.complaintDetailsTooShort ??
                  'اكتب ${ProviderComplaintSheet.minDetailsLength} حرف على الأقل عشان فريقنا يفهم المشكلة.')
            : null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    final profileState = context.read<ProfileCubit>().state;
    final profile = profileState is ProfileLoaded ? profileState.profile : null;
    final actor = profile?.role == 'provider' ? 'المزوّد' : 'العميل';

    setState(() {
      _isSending = true;
      _error = null;
    });

    try {
      final id = await Supabase.instance.client.rpc(
        'submit_support_ticket',
        params: buildSubmitSupportTicketParams(
          kind: 'complaint',
          category: _reasonLabel(reason, l10n),
          subject: 'شكوى ضد المزوّد ${_shortName(widget.provider.fullName)}',
          body: _buildTicketBody(
            actor: actor,
            clientName: profile?.fullName.trim() ?? '',
            reasonLabel: _reasonLabel(reason, l10n),
            details: details,
          ),
        ),
      );
      if (!mounted) return;
      setState(() {
        _ticketId = id?.toString();
        _isSending = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = RpcErrorTranslator.translate(e, l10n);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = l10n?.rpcErrorGeneric ?? 'حدث خطأ في الاتصال، حاول مرة أخرى.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final sheetBg =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: AbsorbPointer(
            absorbing: _isSending,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              child: _ticketId != null
                  ? _buildSuccess(isDark, l10n)
                  : _buildComposer(isDark, l10n, sheetBg),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(
    bool isDark,
    AppLocalizations? l10n,
    Color sheetBg,
  ) {
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: secondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n?.complaintTicketTitle ?? 'تذكرة شكوى ضد مزوّد',
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n?.complaintTicketSubtitle ??
                        'شكوتك توصل لفريق محور مباشرة، وتقدر تتابع الرد من «تذاكراتي».',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      height: 1.6,
                      color: secondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.close_rounded, color: secondary),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 12, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.flag_rounded,
                        size: 18,
                        color: AppColors.error,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'شكوى مزوّد · محور',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: secondary,
                        ),
                      ),
                    ),
                    _buildStamp(l10n),
                  ],
                ),
              ),
              _Perforation(color: border, notchColor: sheetBg),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
                child: Row(
                  children: [
                    AvatarWidget(
                      avatarId: widget.provider.avatarId,
                      photoUrl: widget.provider.avatarUrl,
                      role: 'provider',
                      size: 44,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.provider.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.serviceLabels.isEmpty
                                ? (l10n?.providerServiceSection ??
                                      'تفاصيل الخدمة')
                                : widget.serviceLabels.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11,
                              color: secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '#${_shortProviderId()}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: secondary.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              _Perforation(color: border, notchColor: sheetBg),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.complaintReasonSection ?? 'سبب الشكوى',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _reasonValues.map((value) {
                        final selected = _reason == value;
                        final selectedBg = isDark ? Colors.white : _ink;
                        return GestureDetector(
                          onTap: () => setState(() {
                            _reason = value;
                            _showReasonError = false;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? selectedBg
                                  : (isDark
                                        ? AppColors.darkSurface
                                        : AppColors.lightSurface),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected ? selectedBg : border,
                              ),
                            ),
                            child: Text(
                              _reasonLabel(value, l10n),
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: selected
                                    ? (isDark ? _ink : Colors.white)
                                    : primary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    if (_showReasonError) ...[
                      const SizedBox(height: 8),
                      Text(
                        l10n?.complaintReasonRequired ?? 'اختر سبب الشكوى الأول',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      l10n?.complaintDetailsSection ?? 'تفاصيل الشكوى',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _detailsController,
                      maxLength: ProviderComplaintSheet.maxDetailsLength,
                      minLines: 3,
                      maxLines: 6,
                      textInputAction: TextInputAction.newline,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          ProviderComplaintSheet.maxDetailsLength,
                        ),
                      ],
                      onChanged: (_) {
                        if (_detailsError != null) {
                          setState(() => _detailsError = null);
                        }
                      },
                      decoration: InputDecoration(
                        hintText:
                            l10n?.complaintDetailsHint ??
                            'اكتب اللي حصل: الوقت، المكان، والاتفاق اللي كان قبل الشغل.',
                        hintMaxLines: 3,
                        counterText: '',
                        alignLabelWithHint: true,
                        errorText: _detailsError,
                        filled: true,
                        fillColor: isDark
                            ? AppColors.darkSurface
                            : AppColors.lightSurface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark ? Colors.white : _ink,
                            width: 1.4,
                          ),
                        ),
                      ),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        height: 1.6,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: secondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n?.complaintNotice ??
                                'الشكاوى الكاذبة أو المتكررة بدون سبب واضح ممكن تتسبب في إيقاف الحساب.',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 10.5,
                              height: 1.6,
                              color: secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 0),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.error,
                    ),
                  ),
                ),
              _Perforation(color: border, notchColor: sheetBg),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isSending ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white : _ink,
                      foregroundColor: isDark ? _ink : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isSending
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: isDark ? _ink : Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            l10n?.complaintSubmit ?? 'إرسال الشكوى',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSuccess(bool isDark, AppLocalizations? l10n) {
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final sheetBg =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final shortId = (_ticketId ?? '').length >= 8
        ? _ticketId!.substring(0, 8)
        : (_ticketId ?? '');

    return Column(
      children: [
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 12, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.mark_email_read_rounded,
                        size: 18,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'شكوى مزوّد · محور',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: secondary,
                        ),
                      ),
                    ),
                    Transform.rotate(
                      angle: -0.07,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.success,
                            width: 1.4,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'تم',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _Perforation(color: border, notchColor: sheetBg),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  children: [
                    Text(
                      l10n?.complaintSuccessTitle ?? 'وصلت شكوتك',
                      style: TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'ضد المزوّد ${widget.provider.fullName}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurface
                            : AppColors.lightSurface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        l10n?.supportTicketNumber(shortId) ??
                            'رقم التذكرة: $shortId',
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: secondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n?.complaintSuccessBody ??
                          'فريق محور هيراجع الشكوى، وتقدر تتابع الرد من «تذاكراتي» في أي وقت.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        height: 1.6,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
              _Perforation(color: border, notchColor: sheetBg),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white : _ink,
                      foregroundColor: isDark ? _ink : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      l10n?.complaintDone ?? 'تمام',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStamp(AppLocalizations? l10n) {
    return Transform.rotate(
      angle: -0.07,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.error, width: 1.4),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          l10n?.complaintTicketStamp ?? 'شكوى',
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            color: AppColors.error,
          ),
        ),
      ),
    );
  }
}

/// فاصل التذكرة المثقّب: خط منقّط بنصف دائرتين في الطرفين بلون الخلفية، فيبدو
/// الكارت تذكرة مقطوعة من الجنب بدل كارت عادي.
class _Perforation extends StatelessWidget {
  const _Perforation({required this.color, required this.notchColor});

  final Color color;
  final Color notchColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      width: double.infinity,
      child: CustomPaint(
        painter: _PerforationPainter(
          lineColor: color,
          notchColor: notchColor,
        ),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter({
    required this.lineColor,
    required this.notchColor,
  });

  final Color lineColor;
  final Color notchColor;

  static const double _notchRadius = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 1.3;

    const dash = 6.0;
    const gap = 5.0;
    var x = _notchRadius + 6;
    final end = size.width - _notchRadius - 6;
    while (x < end) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, end), y),
        line,
      );
      x += dash + gap;
    }

    final notch = Paint()..color = notchColor;
    canvas.drawCircle(Offset(0, y), _notchRadius, notch);
    canvas.drawCircle(Offset(size.width, y), _notchRadius, notch);
  }

  @override
  bool shouldRepaint(_PerforationPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.notchColor != notchColor;
}
