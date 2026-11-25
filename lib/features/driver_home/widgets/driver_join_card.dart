import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/services/service_type_directory.dart';
import '../../../l10n/app_localizations.dart';
import '../driver_home_data.dart';

/// بطاقة الانضمام: إدخال كود المؤسسة → معاينة المؤسسة → إرسال طلب الانضمام.
/// البحث والطلب عبر دالتين خادميتين مغلقتين؛ لا قراءة مباشرة لجدول المزوّدين.
class DriverJoinCard extends StatefulWidget {
  final bool isDark;

  /// تُستدعى بعد نجاح طلب الانضمام حتى تعيد الشاشة جلب حالتها كاملة.
  final VoidCallback onRequested;

  const DriverJoinCard({
    super.key,
    required this.isDark,
    required this.onRequested,
  });

  @override
  State<DriverJoinCard> createState() => _DriverJoinCardState();
}

class _DriverJoinCardState extends State<DriverJoinCard> {
  final _codeController = TextEditingController();
  bool _searching = false;
  bool _sending = false;
  OrgLookupResult? _result;
  String? _emptyMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final l10n = AppLocalizations.of(context);
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty || _searching) return;

    setState(() {
      _searching = true;
      _emptyMessage = null;
      _result = null;
    });
    try {
      final raw = await Supabase.instance.client.rpc(
        'lookup_org_by_code',
        params: {'p_code': code},
      );
      if (!mounted) return;
      setState(() {
        _searching = false;
        if (raw is Map<String, dynamic>) {
          _result = OrgLookupResult.fromJson(raw);
        } else {
          _emptyMessage = l10n?.driverOrgNotFound ??
              'لا توجد مؤسسة بهذا الكود. تأكد من الكود وحاول مرة أخرى.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _searching = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  Future<void> _sendRequest() async {
    final l10n = AppLocalizations.of(context);
    if (_sending || _result == null) return;
    setState(() => _sending = true);
    try {
      await Supabase.instance.client.rpc(
        'create_join_request',
        params: {'p_org_code': _codeController.text.trim().toUpperCase()},
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _result = null;
      });
      _codeController.clear();
      widget.onRequested();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final isDark = widget.isDark;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.orangePrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.groups_rounded,
                  color: AppColors.orangePrimary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.driverJoinTitle ?? 'انضم إلى مؤسسة',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Zain' : 'Poppins',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n?.driverJoinSubtitle ??
                          'أدخل كود المؤسسة الذي حصلت عليه من مسؤولها للانضمام إليها.',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Cairo' : 'Poppins',
                        fontSize: 12.5,
                        height: 1.45,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeController,
                  textDirection: TextDirection.ltr,
                  textCapitalization: TextCapitalization.characters,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z]')),
                    LengthLimitingTextInputFormatter(6),
                    _UpperCaseFormatter(),
                  ],
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 6,
                    color: textPrimary,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n?.driverOrgCodeLabel ?? 'كود المؤسسة',
                    hintText: l10n?.driverOrgCodeHint ?? 'مثال: A1B2C3',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                  ),
                  onSubmitted: (_) => _search(),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _searching ? null : _search,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orangePrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                  child: _searching
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.2,
                          ),
                        )
                      : Text(
                          l10n?.driverOrgSearch ?? 'بحث',
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (_emptyMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _emptyMessage!,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                color: AppColors.error,
              ),
            ),
          ],
          if (_result != null) ...[
            const SizedBox(height: 16),
            _OrgPreview(
              result: _result!,
              isDark: isDark,
              isArabic: isArabic,
              sending: _sending,
              onSend: _sendRequest,
            ),
          ],
        ],
      ),
    );
  }
}

class _OrgPreview extends StatelessWidget {
  final OrgLookupResult result;
  final bool isDark;
  final bool isArabic;
  final bool sending;
  final VoidCallback onSend;

  const _OrgPreview({
    required this.result,
    required this.isDark,
    required this.isArabic,
    required this.sending,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final serviceNames = result.services
        .map((id) => ServiceTypeDirectory.instance.nameFor(id, isArabic) ?? id)
        .where((name) => name.trim().isNotEmpty)
        .toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n?.driverOrgPreviewTitle ?? 'تم العثور على المؤسسة',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.success,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            result.workshopName,
            style: TextStyle(
              fontFamily: isArabic ? 'Zain' : 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          if ((result.address ?? '').isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              result.address!,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                color: textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Chip(
                label:
                    '${l10n?.driverOrgUnitsLabel ?? 'الوحدات النشطة'}: ${result.unitsActive}',
              ),
              for (final name in serviceNames) _Chip(label: name),
            ],
          ),
          const SizedBox(height: 14),
          if (!result.acceptsDrivers)
            Text(
              l10n?.driverOrgNotAccepting ??
                  'هذه المؤسسة فردية ولا تستقبل انضمام سائقين.',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                color: AppColors.error,
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: sending ? null : onSend,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orangePrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: sending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.2,
                        ),
                      )
                    : Text(
                        l10n?.driverOrgRequestJoin ?? 'إرسال طلب انضمام',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;

  const _Chip({required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
      ),
    );
  }
}

/// كود المؤسسة يُدخل بأي حالة لكن يُرسل دائمًا بأحرف كبيرة.
class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
