import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/avatar_config.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/provider_details.dart';
import '../../core/services/image_compression_service.dart';
import '../../core/services/sound_effects_service.dart';
import '../../core/services/user_block_params.dart';
import '../../core/widgets/block_reason_sheet.dart';
import '../../features/service_request/service_request_draft.dart';
import '../../l10n/app_localizations.dart';
import 'order_rpc_params.dart';
import '../../core/services/app_messenger.dart';

class ProviderDetailsScreen extends StatefulWidget {
  final String providerId;

  const ProviderDetailsScreen({super.key, required this.providerId});

  @override
  State<ProviderDetailsScreen> createState() => _ProviderDetailsScreenState();
}

class _ProviderDetailsScreenState extends State<ProviderDetailsScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  final ServiceRequestDraftStore _draftStore = ServiceRequestDraftStore();
  static const ImageCompressionService _compressionService =
      ImageCompressionService();

  ProviderDetails? _provider;
  Map<String, String> _serviceNames = {};
  bool _isLoading = true;
  bool _isSending = false;
  bool _isBlocking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await _client.rpc(
        'get_provider_details',
        params: {'p_provider_id': widget.providerId},
      );

      final rows = response as List;
      if (rows.isEmpty) {
        if (mounted) {
          setState(
            () => _error =
                AppLocalizations.of(context)?.providerDataUnavailable ??
                'بيانات المزوّد غير متاحة',
          );
        }
        return;
      }

      final provider = ProviderDetails.fromJson(
        Map<String, dynamic>.from(rows.first as Map),
      );

      final services = await _client
          .from('service_types')
          .select('id, name_ar');
      final serviceNames = {
        for (final row in services)
          row['id'] as String: row['name_ar'] as String? ?? row['id'] as String,
      };

      if (mounted) {
        setState(() {
          _provider = provider;
          _serviceNames = serviceNames;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _error =
              l10n?.providerLoadFailed(e.toString()) ??
              'تعذّر تحميل بيانات المزوّد: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _sendRequest() async {
    if (_isSending) return;
    final l10n = AppLocalizations.of(context);

    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      _showError(l10n?.mustLoginToSend ?? 'يجب تسجيل الدخول لإرسال الطلب');
      return;
    }

    // النموذج لم يعد في المكدس، فمصدر البيانات هو المسودة المحفوظة.
    final draft = await _draftStore.load();
    final missingDraft =
        draft == null ||
        draft.userId != userId ||
        draft.serviceTypeId == null ||
        draft.latitude == null ||
        draft.longitude == null ||
        draft.vehicleId == null;
    if (missingDraft) {
      _showError(
        l10n?.requestDataNotFound ??
            'تعذّر العثور على بيانات الطلب، يرجى إعادة إدخاله من جديد',
      );
      return;
    }

    setState(() => _isSending = true);

    // مسارات الصور المرفوعة — تُحذف عند فشل الطلب كي لا تبقى ملفات يتيمة.
    final uploadedPaths = <String>[];
    try {
      // ضغط ورفع الصور لحظة الإرسال فقط (لا نرفع شيئاً إن لم يُرسَل الطلب).
      final imageUrls = <String>[];
      final validPaths = draft.imagePaths
          .where((path) => File(path).existsSync())
          .toList();
      for (var i = 0; i < validPaths.length; i++) {
        final compressed = await _compressionService.compress(
          File(validPaths[i]),
        );
        final fileExt = compressed.path.split('.').last;
        final filePath =
            'orders/$userId/${DateTime.now().millisecondsSinceEpoch}_$i.$fileExt';
        await _client.storage
            .from('order-attachments')
            .upload(
              filePath,
              compressed,
              fileOptions: const FileOptions(
                cacheControl: '3600',
                upsert: false,
              ),
            );
        uploadedPaths.add(filePath);
        imageUrls.add(
          _client.storage.from('order-attachments').getPublicUrl(filePath),
        );
      }

      // إنشاء الطلب ذرّياً مع المزوّد المختار (SECURITY DEFINER): صف واحد
      // يكتمل بـ provider_id وrespond_deadline وإشعار المزوّد. الخادم يتحقق
      // من ملكية السيارة ويشتق لقطة الماركة/الموديل/الفئة/اللون/اللوحة من
      // الكتالوج — لا يرسل العميل أي بيانات سيارة ولا رقم هاتف.
      final newOrderId =
          await _client.rpc(
                'create_order_for_provider',
                params: buildCreateOrderForProviderParams(
                  providerId: widget.providerId,
                  serviceTypeId: draft.serviceTypeId,
                  vehicleId: draft.vehicleId,
                  latitude: draft.latitude,
                  longitude: draft.longitude,
                  notes: draft.notes,
                  autoCancel: draft.autoCancel,
                  attachments: imageUrls.isEmpty ? null : imageUrls,
                ),
              )
              as String;

      await _draftStore.clear();

      unawaited(SoundEffectsService.instance.play(SoundEffect.requestSent));
      if (!mounted) return;
      setState(() => _isSending = false);
      // بعد الإرسال لا معنى للرجوع إلى خطوات إنشاء الطلب (المسودة مُسحت)،
      // وطلب جديد يتجاوز سقف الطلبين النشطين ممنوع خادمياً. go يجعل
      // التتبّع هو الشاشة الوحيدة، فيعود زر الرجوع منها إلى رئيسية الدور
      // مباشرة.
      context.go('/request/track?orderId=$newOrderId');
    } catch (e) {
      // تراجع عن الصور: لا نترك ملفات يتيمة عند فشل إنشاء الطلب.
      for (final path in uploadedPaths) {
        try {
          await _client.storage.from('order-attachments').remove([path]);
        } catch (cleanupError) {
          debugPrint('attachment cleanup failed: $cleanupError');
        }
      }
      if (mounted) {
        setState(() => _isSending = false);
        final l10n = AppLocalizations.of(context);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, l10n),
          background: AppColors.error,
        );
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    AppMessenger.showToast(context, message, background: AppColors.error);
  }

  Future<void> _callProvider() async {
    final phone = _provider?.phoneNumber;
    if (phone == null || phone.isEmpty) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.phoneUnavailable ?? 'رقم الهاتف غير متاح',
        background: AppColors.error,
      );
      return;
    }

    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.cannotCallNumber ??
            'لا يمكن الاتصال بهذا الرقم',
        background: AppColors.error,
      );
    }
  }

  /// الحظر يُنفَّذ على الخادم: `block_user` يُسقط المزوّد من `get_nearest_providers`
  /// و`get_map_providers` ويرفض `create_order_for_provider` لهذا المالك.
  Future<void> _blockProvider() async {
    if (_isBlocking) return;
    final l10n = AppLocalizations.of(context);

    final choice = await showBlockReasonSheet(context);
    if (choice == null || !mounted) return;

    setState(() => _isBlocking = true);
    try {
      await _client.rpc(
        'block_user',
        params: buildBlockUserParams(
          targetId: widget.providerId,
          reasonCode: choice.code,
          reasonText: choice.text,
        ),
      );
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.blockProviderDone ?? 'تم حظر المزوّد',
      );
      // النتيجة true تُخبر شاشة القائمة بأن تعيد التحميل فورًا.
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBlocking = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.providerDetailsTitle ?? 'بيانات المزوّد',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.orangePrimary),
            )
          : _error != null
          ? _buildError(context, isDark)
          : _buildContent(context, isDark),
    );
  }

  Widget _buildError(BuildContext context, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, bool isDark) {
    final p = _provider!;
    final l10n = AppLocalizations.of(context);
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final serviceLabels = p.services.map((s) => _serviceNames[s] ?? s).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderCard(p, isDark, l10n, serviceLabels),
          const SizedBox(height: 16),
          _buildDetailsCard(p, isDark, l10n),
          const SizedBox(height: 4),
          // الملف العام: التخصصات + عدد الطلبات المكتملة + آراء العملاء.
          // شاشة منفصلة لأنها تُفتح أيضًا من رابط QR خارجي ومن ملف المزوّد.
          TextButton.icon(
            onPressed: () async {
              final blocked = await context.push<bool>(
                '/provider/profile?providerId=${p.providerId}',
              );
              // حظر من الملف العام: نغلق التفاصيل نفسها أيضًا لتعيد القائمة
              // أو الخريطة تحميلها فورًا.
              if (blocked == true && context.mounted) context.pop(true);
            },
            icon: const Icon(
              Icons.reviews_outlined,
              size: 18,
              color: AppColors.orangePrimary,
            ),
            label: Text(
              l10n?.viewProviderProfileAndReviews ?? 'الملف الشخصي والتقييمات',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.orangePrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // توضيح قبل الإرسال: الطلب يذهب لهذا المزوّد وحده وله مهلة رد.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 16, color: secondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n?.sendRequestNote ??
                      'سيُرسل الطلب لهذا المزوّد فقط، وله مهلة قصيرة للرد قبل الإلغاء التلقائي.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    height: 1.5,
                    color: secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _isSending ? null : _sendRequest,
              icon: _isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                l10n?.sendRequestToProvider ?? 'إرسال الطلب لهذا المزوّد',
                style: const TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _callProvider,
              icon: const Icon(Icons.phone_rounded, size: 18),
              label: Text(
                l10n?.call ?? 'اتصال مباشر',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.success,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.success),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // الحظر آخر خيار وبشكل ثانوي: يُخفي المزوّد من القوائم والخريطة
          // على الخادم، ويُلغى من الإعدادات ← المحظورون.
          Center(
            child: TextButton.icon(
              onPressed: _isBlocking ? null : _blockProvider,
              icon: _isBlocking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.error,
                      ),
                    )
                  : Icon(
                      Icons.block_rounded,
                      size: 18,
                      color: secondary.withValues(alpha: 0.8),
                    ),
              label: Text(
                l10n?.blockProviderAction ?? 'حظر هذا المزوّد',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: secondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(
    ProviderDetails p,
    bool isDark,
    AppLocalizations? l10n,
    List<String> serviceLabels,
  ) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final availabilityColor = p.isBusy
        ? AppColors.warning
        : (p.isOnline ? AppColors.success : AppColors.error);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          AvatarWidget(
            avatarId: p.avatarId,
            role: 'provider',
            size: 84,
            photoUrl: p.avatarUrl,
          ),
          const SizedBox(height: 12),
          Text(
            p.workshopName.isNotEmpty ? p.workshopName : p.fullName,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
          if (p.fullName.isNotEmpty && p.workshopName.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              p.fullName,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                color: secondary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.star_rounded,
                size: 18,
                color: AppColors.notifRating,
              ),
              const SizedBox(width: 4),
              Text(
                p.ratingLabel(l10n),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  color: secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: availabilityColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: availabilityColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  p.isBusy
                      ? (l10n?.providerBusyNow ?? 'مشغول بطلب الآن')
                      : p.isOnline
                      ? (l10n?.availableNow ?? 'متاح الآن')
                      : (l10n?.availabilityOfflineTitle ?? 'غير متاح حالياً'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: availabilityColor,
                  ),
                ),
              ],
            ),
          ),
          if (serviceLabels.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: serviceLabels
                  .map(
                    (s) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.orangePrimary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        s,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.orangePrimary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  /// بطاقة واحدة لبيانات التواصل والخدمة بدل صناديق منفصلة — أقل ضجيجاً.
  Widget _buildDetailsCard(
    ProviderDetails p,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final rows = <Widget>[
      _buildDetailRow(
        isDark,
        icon: Icons.phone_rounded,
        value: p.phoneNumber.isNotEmpty ? p.phoneNumber : '—',
        onTap: p.phoneNumber.isNotEmpty ? _callProvider : null,
        showCall: p.phoneNumber.isNotEmpty,
      ),
      if (p.address.isNotEmpty)
        _buildDetailRow(isDark, icon: Icons.place_outlined, value: p.address),
      _buildDetailRow(
        isDark,
        icon: Icons.support_agent_rounded,
        value: p.supportScopeLabel(l10n),
      ),
      _buildDetailRow(
        isDark,
        icon: Icons.car_repair,
        value: p.hasVehicle
            ? (p.vehicleType ?? (l10n?.hasServiceVehicle ?? 'لديه سيارة خدمة'))
            : (l10n?.noServiceVehicle ?? 'بدون سيارة خدمة'),
      ),
    ];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i != rows.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                color: border,
                indent: 14,
                endIndent: 14,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    bool isDark, {
    required IconData icon,
    required String value,
    VoidCallback? onTap,
    bool showCall = false,
  }) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.orangePrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
          if (showCall)
            const Icon(Icons.call_rounded, size: 18, color: AppColors.success),
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: row,
    );
  }
}
