import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/auth/profile_cubit.dart';
import '../../core/auth/role_gate.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/provider_details.dart';
import '../../core/models/vehicle.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/image_compression_service.dart';
import '../../core/services/provider_verification_service.dart';
import '../../core/services/service_type_directory.dart';
import '../../core/services/sound_effects_service.dart';
import '../../core/services/user_block_params.dart';
import '../../core/services/vehicle_catalog_service.dart';
import '../../core/widgets/block_reason_sheet.dart';
import '../../core/widgets/collapsing_header_scroll.dart';
import '../../core/widgets/grouped_card.dart';
import '../../core/widgets/offline_view.dart';
import '../../core/widgets/provider_identity_card.dart';
import '../../core/widgets/verified_badge.dart';
import '../../features/provider_profile/provider_deep_link.dart';
import '../../features/service_request/service_request_draft.dart';
import '../../l10n/app_localizations.dart';
import 'order_rpc_params.dart';
import '../../core/services/app_messenger.dart';

class ProviderDetailsScreen extends StatefulWidget {
  final String providerId;

  /// نسخة سابقة من بيانات المزوّد من شاشة القائمة/الخريطة. إن وُجدت تُرسم
  /// الشاشة فورًا بها، ويعمل نداء RPC في الخلفية لتحديثها بدل حجب الشاشة.
  final ProviderDetails? initialProvider;

  const ProviderDetailsScreen({
    super.key,
    required this.providerId,
    this.initialProvider,
  });

  @override
  State<ProviderDetailsScreen> createState() => _ProviderDetailsScreenState();
}

class _ProviderDetailsScreenState extends State<ProviderDetailsScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  final ServiceRequestDraftStore _draftStore = ServiceRequestDraftStore();
  static const ImageCompressionService _compressionService =
      ImageCompressionService();

  ProviderDetails? _provider;
  bool _isVerified = false;
  Map<String, String> _serviceNames = {};
  ServiceRequestDraft? _draft;
  VehicleSummary? _draftVehicle;
  bool _isLoading = true;
  bool _isSending = false;
  bool _isBlocking = false;
  String? _error;
  LoadFailure? _failure;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialProvider;
    if (initial != null) {
      _provider = initial;
      _isLoading = false;
      unawaited(_loadVerification(initial.providerId));
    }
    unawaited(_loadDraft());
    _load();
  }

  /// التوثيق لا يمنع فتح الشاشة: يُحمَّل بالتوازي وتظهر العلامة عند وصوله.
  Future<void> _loadVerification(String providerId) async {
    await ProviderVerificationService.instance.ensureLoaded([providerId]);
    if (!mounted) return;
    final verified = ProviderVerificationService.instance.isVerified(
      providerId,
    );
    if (verified != _isVerified) setState(() => _isVerified = verified);
  }

  /// المسودة المحفوظة من نموذج الطلب: منها نعرف هل فعّل العميل الإلغاء
  /// التلقائي (فتظهر ملاحظته فقط حينها) ومنها مجال الخدمة الذي اختاره فيأخذ
  /// الكارت العلوي لونه. بلا مسودة (فتح من الخريطة أو رابط QR) لا نفترض شيئاً.
  Future<void> _loadDraft() async {
    try {
      final draft = await _draftStore.load();
      if (!mounted || draft == null) return;
      if (draft.userId != _client.auth.currentUser?.id) return;
      setState(() => _draft = draft);
      if (_hasOrderToSend) unawaited(_loadDraftVehicle(draft));
    } catch (_) {
      // بلا مسودة نكمل بلا ملاحظة وباللون المستنبط من تخصصات المزوّد.
    }
  }

  /// سيارة الطلب من جدول `vehicles` + أسماء الكتالوج — لعرضها في ملخص الطلب.
  /// فشل التحميل يخفي سطر السيارة فقط، ولا يمنع الإرسال.
  Future<void> _loadDraftVehicle(ServiceRequestDraft draft) async {
    final vehicleId = draft.vehicleId;
    if (vehicleId == null) return;
    try {
      final catalog = await VehicleCatalogService.instance.load();
      final row = await _client
          .from('vehicles')
          .select(
            'id, user_id, trim_id, model_year, color_id, '
            'plate_letters, plate_digits, is_default, created_at',
          )
          .eq('id', vehicleId)
          .maybeSingle();
      if (!mounted || row == null) return;
      final summary = Vehicle.fromJson(row).resolve(catalog);
      setState(() => _draftVehicle = summary);
    } catch (_) {
      // نكمل بملخص بلا سطر السيارة.
    }
  }

  /// هل معنا مسودة كاملة تصلح لإنشاء طلب؟ الصفحة تُفتح أيضاً من الخريطة بلا
  /// أي طلب، وحينها لا يوجد ما يُرسَل — فلا نعرض ملخصاً ولا زر إرسال يفشل حتماً.
  /// الشروط نفسها التي يتحقق منها `_sendRequest` قبل الإرسال.
  bool get _hasOrderToSend {
    final draft = _draft;
    return draft != null &&
        draft.serviceTypeId != null &&
        draft.latitude != null &&
        draft.longitude != null &&
        draft.vehicleId != null;
  }

  /// لون هوية المجال: الخدمة التي اختارها العميل إن كانت من تخصصات المزوّد،
  /// وإلا أول تخصص له — فلا يظهر لون لا علاقة له بالطلب.
  Color get _accent {
    final services = _provider?.services ?? const <String>[];
    final selected = _draft?.serviceTypeId;
    if (selected != null && services.contains(selected)) {
      return AppColors.serviceAccent(selected);
    }
    return AppColors.serviceAccent(services.isEmpty ? null : services.first);
  }

  bool get _autoCancelEnabled => _draft?.autoCancel ?? false;

  Future<void> _load() async {
    try {
      final response = await _client.rpc(
        'get_provider_details',
        params: {'p_provider_id': widget.providerId},
      );

      final rows = response as List;
      if (rows.isEmpty) {
        // لا نطمس نسخة القائمة إن كانت معروضة: أسوأ الحالات بيانات أقدم قليلًا.
        if (!mounted || _provider != null) return;
        setState(() {
          _failure = LoadFailure.failed;
          _error =
              AppLocalizations.of(context)?.providerDataUnavailable ??
              'بيانات المزوّد غير متاحة';
          _isLoading = false;
        });
        return;
      }

      final provider = ProviderDetails.fromJson(
        Map<String, dynamic>.from(rows.first as Map),
      );
      unawaited(_loadVerification(provider.providerId));

      // أسماء الخدمات من الذاكرة المشتركة (تُحمَّل مرة واحدة عند الإقلاع) بدل
      // استعلام service_types في كل فتحة للشاشة.
      await ServiceTypeDirectory.instance.ensureLoaded();
      final serviceNames = {
        for (final type in ServiceTypeDirectory.instance.all)
          type.id: type.nameAr,
      };

      if (mounted) {
        setState(() {
          _provider = provider;
          _serviceNames = serviceNames;
          _isLoading = false;
        });
      }
    } catch (_) {
      // مع نسخة معروضة نتجاهل فشل التحديث الصامت؛ الخطأ يُعرض فقط حين لا شيء.
      if (!mounted || _provider != null) return;
      // النص الخام للاستثناء (ClientException / SocketException) لا يُعرض
      // للمستخدم أبدًا: نصنّف الفشل أولًا — انقطاع شبكة ⇒ «لا يوجد اتصال»،
      // غير ذلك ⇒ رسالة عامة — مع زر إعادة محاولة في الحالتين.
      final l10n = AppLocalizations.of(context);
      final failure = await classifyLoadFailure();
      if (!mounted) return;
      setState(() {
        _failure = failure;
        _error =
            l10n?.providerLoadFailed ??
            'تعذّر تحميل بيانات المزوّد. تأكد من اتصالك وحاول تاني.';
        _isLoading = false;
      });
    }
  }

  void _retryLoad() {
    setState(() {
      _isLoading = true;
      _error = null;
      _failure = null;
    });
    unawaited(_load());
  }

  Future<void> _sendRequest() async {
    if (_isSending) return;
    final l10n = AppLocalizations.of(context);

    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      _showError(l10n?.mustLoginToSend ?? 'يجب تسجيل الدخول لإرسال الطلب');
      return;
    }

    // القفل قبل أول await: سابقًا كان يُفعَّل بعد تحميل المسودة، فنقرتان
    // سريعتان تمرّان من الحارس وتُنشئان طلبين لنفس المشكلة.
    setState(() => _isSending = true);

    // النموذج لم يعد في المكدس، فمصدر البيانات هو المسودة المحفوظة.
    ServiceRequestDraft? draft;
    try {
      draft = await _draftStore.load();
    } catch (_) {
      draft = null;
    }
    final missingDraft =
        draft == null ||
        draft.userId != userId ||
        draft.serviceTypeId == null ||
        draft.latitude == null ||
        draft.longitude == null ||
        draft.vehicleId == null;
    if (missingDraft) {
      if (mounted) setState(() => _isSending = false);
      _showError(
        l10n?.requestDataNotFound ??
            'تعذّر العثور على بيانات الطلب، يرجى إعادة إدخاله من جديد',
      );
      return;
    }

    // مسارات الصور المرفوعة — تُحذف عند فشل الطلب كي لا تبقى ملفات يتيمة.
    final uploadedPaths = <String>[];
    try {
      // ضغط الصور محلي ومتسلسل (احتواء الذاكرة)، ثم رفعها كلها معاً: كل
      // ثانية يقضيها الرفع تؤجّل إنشاء الطلب ووصول إشعار المزوّد.
      final validPaths = draft.imagePaths
          .where((path) => File(path).existsSync())
          .toList();
      final compressedImages = <File>[];
      for (final path in validPaths) {
        compressedImages.add(
          await _compressionService.compress(File(path)),
        );
      }
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final uploadedInOrder = List<String?>.filled(compressedImages.length, null);
      await Future.wait(
        List.generate(compressedImages.length, (i) async {
          final compressed = compressedImages[i];
          final fileExt = compressed.path.split('.').last;
          final filePath = 'orders/$userId/${stamp}_$i.$fileExt';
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
          uploadedInOrder[i] = filePath;
          uploadedPaths.add(filePath);
        }),
      );
      final imageUrls = [
        for (final path in uploadedInOrder)
          if (path != null)
            _client.storage.from('order-attachments').getPublicUrl(path),
      ];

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

  /// الملف العام: التخصصات + عدد الطلبات المكتملة + آراء العملاء.
  Future<void> _openProfile() async {
    final blocked = await context.push<bool>(
      '/provider/profile?providerId=${widget.providerId}',
    );
    // حظر من الملف العام: نغلق التفاصيل نفسها أيضًا لتعيد القائمة أو الخريطة
    // تحميلها فورًا.
    if (blocked == true && mounted) context.pop(true);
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
    final contentReady = !_isLoading && _error == null && _provider != null;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      // الشريط العلوي يبقى لحالتي التحميل والفشل فقط: بعد وصول البيانات يصبح
      // رجوع الشاشة داخل بطاقة الهوية، ويحل الشريط الرفيع محل الشريط عند التمرير.
      appBar: contentReady
          ? null
          : AppBar(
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
          ? (_failure == LoadFailure.offline
                ? OfflineView(onRetry: _retryLoad)
                : LoadFailedView(message: _error!, onRetry: _retryLoad))
          : _buildContent(context, isDark),
      // إرسال الطلب والاتصال ثابتان أسفل الشاشة — لا سحب للوصول إليهما.
      bottomNavigationBar: contentReady
          ? _buildActionBar(isDark, l10n)
          : null,
    );
  }

  /// شريط الإجراءات السفلي: «إرسال الطلب» بلون المجال و«اتصال» بجانبه؛ ومن
  /// يفتح الشاشة بلا طلب (خريطة/QR) يرى زر الاتصال وحده بعرض كامل.
  Widget _buildActionBar(bool isDark, AppLocalizations? l10n) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final background =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final accent = _accent;
    final hasOrder = _hasOrderToSend;
    final phoneAvailable = (_provider?.phoneNumber ?? '').isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.97),
        border: Border(top: BorderSide(color: borderColor, width: 0.6)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              if (hasOrder) ...[
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _isSending ? null : _sendRequest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor:
                            accent.withValues(alpha: 0.55),
                        disabledForegroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_isSending)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            else
                              const Icon(
                                Icons.send_rounded,
                                size: 19,
                                color: Colors.white,
                              ),
                            const SizedBox(width: 9),
                            Text(
                              l10n?.sendRequest ?? 'إرسال الطلب',
                              maxLines: 1,
                              style: const TextStyle(
                                fontFamily: 'Zain',
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: hasOrder ? 2 : 1,
                child: SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: phoneAvailable ? _callProvider : null,
                    icon: const Icon(Icons.phone_rounded, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        l10n?.call ?? 'اتصال مباشر',
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.success,
                        ),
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
              ),
            ],
          ),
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

    // الحظر أداة عميل تجاه مزوّد آخر فقط: لا يظهر لمزوّد يتصفح زميلاً، ولا
    // لصاحب الصفحة نفسه (كان الزر يظهر له ويُخفق على الخادم بـ CANNOT_BLOCK_SELF).
    final profileState = context.watch<ProfileCubit>().state;
    final viewerRole = profileState is ProfileLoaded
        ? AppRole.tryParse(profileState.profile.role)
        : null;
    final canBlock =
        viewerRole == AppRole.carOwner &&
        _client.auth.currentUser?.id != widget.providerId;

    final serviceLabels = p.services.map((s) => _serviceNames[s] ?? s).toList();

    return SafeArea(
      bottom: false,
      child: CollapsingHeaderScroll(
        // بطاقة الهوية هي الهيدر المتقلّص: تكبر التمرير تصعد وتصغر، والملخص
        // والإرسال تحتها — بنفس فكرة كارت صفحة إنشاء الطلب.
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Stack(
            children: [
              ProviderIdentityCard(
                provider: p,
                accent: _accent,
                qrData: buildProviderProfileLink(p.providerId),
                serviceLabels: serviceLabels,
                isVerified: _isVerified,
                footer: Center(
                  child: _ProfileHintButton(
                    label: l10n?.viewProviderProfile ?? 'عرض الملف الشخصي',
                    onPressed: _openProfile,
                  ),
                ),
              ),
              PositionedDirectional(
                top: 10,
                start: 10,
                child: _HeaderCircleButton(
                  icon: Icons.arrow_back_ios_rounded,
                  onTap: () => context.pop(),
                  tooltip: l10n?.backLabel ?? 'رجوع',
                ),
              ),
            ],
          ),
        ),
        pinnedBar: _buildPinnedBar(p, isDark, l10n),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildContactCard(p, isDark, l10n),
                  const SizedBox(height: 12),
                  _buildServiceCard(p, isDark, l10n),
                  // قسم الإرسال كله يخصّ صفحة الطلب فقط: تُفتح الشاشة من
                  // الخريطة أيضاً بلا أي طلب، وحينها تبقى صفحة تعريف بالمزوّد
                  // بلا ملخص ولا زر إرسال في الشريط السفلي.
                  if (_hasOrderToSend) ...[
                    const SizedBox(height: 12),
                    _buildOrderSummaryCard(isDark, l10n, _draft!),
                    // ملاحظة الإلغاء التلقائي تظهر فقط لو فعّله العميل في نموذج
                    // الطلب؛ من لم يفعّله لا يُربك بمهلة لا تنطبق على طلبه.
                    if (_autoCancelEnabled) ...[
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: secondary,
                          ),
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
                    ],
                  ],
                  if (canBlock) ...[
                    const SizedBox(height: 10),
                    // الحظر آخر خيار وبشكل ثانوي: يُخفي المزوّد من القوائم
                    // والخريطة على الخادم، ويُلغى من الإعدادات ← المحظورون.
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// الشريط الرفيع الثابت بعد تمرير بطاقة الهوية: رجوع + اسم المزوّد.
  Widget _buildPinnedBar(
    ProviderDetails p,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final accent = _accent;
    final gradientStart = Color.lerp(const Color(0xFF17171B), accent, 0.20)!;
    final gradientEnd = Color.lerp(const Color(0xFF17171B), accent, 0.62)!;
    final title = p.workshopName.isNotEmpty ? p.workshopName : p.fullName;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      height: 52,
      padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 14, 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [gradientStart, gradientEnd],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isDark ? 0.22 : 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          _HeaderCircleButton(
            icon: Icons.arrow_back_ios_rounded,
            onTap: () => context.pop(),
            tooltip: l10n?.backLabel ?? 'رجوع',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (_isVerified) ...[
                  const SizedBox(width: 5),
                  const VerifiedBadge(size: 16),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ملخص الطلب الذي سيُرسَل للمزوّد: الخدمة والسيارة والوصف والصور، مع رابط
  /// «تعديل» يفتح نموذج الطلب على المسودة نفسها. الغرض أن يرى العميل بالضبط
  /// ما سيصل للمزوّد قبل أن يضغط الإرسال.
  Widget _buildOrderSummaryCard(
    bool isDark,
    AppLocalizations? l10n,
    ServiceRequestDraft draft,
  ) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final accent = _accent;
    final serviceName =
        _serviceNames[draft.serviceTypeId] ??
        draft.serviceTypeId ??
        (l10n?.unknownServiceType ?? 'نوع الخدمة غير معروف');
    final notes = draft.notes.trim();
    final car = _draftVehicle;
    final carText = car == null
        ? null
        : [
            car.title(isArabic),
            if (car.vehicle.plateNumber != null) car.vehicle.plateNumber!,
          ].join(' · ');

    return GroupedCard(
      header: GroupedSectionHeader(
        title: l10n?.requestSummaryTitle ?? 'طلبك',
        action: TextButton.icon(
          onPressed: () =>
              context.push('/request/create?serviceId=${draft.serviceId}'),
          icon: const Icon(Icons.edit_rounded, size: 15),
          label: Text(l10n?.editRequestAction ?? 'تعديل'),
          style: TextButton.styleFrom(
            foregroundColor: accent,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      children: [
        _buildInfoRow(
          isDark,
          icon: Icons.home_repair_service_rounded,
          label: l10n?.summaryServiceLabel ?? 'نوع الخدمة',
          value: serviceName,
        ),
        if (carText != null)
          _buildInfoRow(
            isDark,
            icon: Icons.directions_car_filled_rounded,
            label: l10n?.summaryCarLabel ?? 'السيارة',
            value: carText,
          ),
        if (notes.isNotEmpty)
          _buildInfoRow(
            isDark,
            icon: Icons.notes_rounded,
            label: l10n?.faultDescription ?? 'وصف العطل / ملاحظات',
            value: notes,
          ),
        if (draft.imagePaths.isNotEmpty)
          _buildInfoRow(
            isDark,
            icon: Icons.photo_library_outlined,
            label: l10n?.summaryPhotosLabel ?? 'الصور المرفقة',
            value: '${draft.imagePaths.length}',
          ),
      ],
    );
  }

  /// بيانات التواصل في كارت مقسّم: أيقونة ملوّنة بلون المجال + تسمية + قيمة،
  /// والهاتف له زر اتصال مباشر في طرف الصف.
  Widget _buildContactCard(
    ProviderDetails p,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    return GroupedCard(
      header: GroupedSectionHeader(
        title: l10n?.providerContactSection ?? 'بيانات التواصل',
      ),
      children: [
        _buildInfoRow(
          isDark,
          icon: Icons.phone_rounded,
          label: l10n?.phoneNumber ?? 'رقم الهاتف',
          value: p.phoneNumber.isNotEmpty ? p.phoneNumber : '—',
          onTap: p.phoneNumber.isNotEmpty ? _callProvider : null,
          trailing: p.phoneNumber.isNotEmpty ? _callBadge() : null,
        ),
        if (p.address.isNotEmpty)
          _buildInfoRow(
            isDark,
            icon: Icons.place_outlined,
            label: l10n?.address ?? 'العنوان',
            value: p.address,
          ),
      ],
    );
  }

  /// تفاصيل الخدمة: نطاق الدعم وسيارة الخدمة — نفس هندسة كارت التواصل.
  Widget _buildServiceCard(
    ProviderDetails p,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    return GroupedCard(
      header: GroupedSectionHeader(
        title: l10n?.providerServiceSection ?? 'تفاصيل الخدمة',
      ),
      children: [
        _buildInfoRow(
          isDark,
          icon: Icons.support_agent_rounded,
          label: l10n?.supportScope ?? 'نطاق الدعم',
          value: p.supportScopeLabel(l10n),
        ),
        _buildInfoRow(
          isDark,
          icon: Icons.car_repair,
          label: l10n?.serviceVehicle ?? 'سيارة الخدمة',
          value: _serviceVehicleLabel(p, l10n),
        ),
      ],
    );
  }

  /// وضع العمل المعلن يحدد النص: عربية ملك تظهر بنوعها، الاستعارة تُنسّق عند
  /// التأكيد، والورشة بلا عربية مكتوبة بصراحة. غياب الوضع = النص القديم.
  String _serviceVehicleLabel(ProviderDetails p, AppLocalizations? l10n) {
    switch (p.workMode) {
      case 'rental':
        return l10n?.workModeRentalVehicleNote ??
            'العربية تُنسّق عند تأكيد الطلب';
      case 'workshop_only':
        return l10n?.workModeWorkshopVehicleValue ??
            'ورشة/معدات — بدون عربية خدمة';
      default:
        if (!p.hasVehicle) {
          return l10n?.noServiceVehicle ?? 'بدون سيارة خدمة';
        }
        return p.vehicleType ??
            (l10n?.hasServiceVehicle ?? 'لديه سيارة خدمة');
    }
  }

  Widget _buildInfoRow(
    bool isDark, {
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    final accent = _accent;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final row = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 21, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: primary,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }

  Widget _callBadge() {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.call_rounded, size: 18, color: AppColors.success),
    );
  }
}

/// زر «عرض الملف الشخصي» داخل الكارت العلوي — نفس فكرة زر «تمييز كمقروءة»:
/// عند فتح الشاشة ينزلق نص الزر من جانب أيقونته والأيقونة تهتزّ هزّة خفيفة،
/// يبقى النص ٥ ثوانٍ ثم يعود وينكمش داخل الأيقونة مع هزّة إغلاق.
class _ProfileHintButton extends StatefulWidget {
  const _ProfileHintButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<_ProfileHintButton> createState() => _ProfileHintButtonState();
}

class _ProfileHintButtonState extends State<_ProfileHintButton>
    with TickerProviderStateMixin {
  static const Duration _holdFor = Duration(seconds: 5);

  late final AnimationController _label = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    reverseDuration: const Duration(milliseconds: 420),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  Timer? _holdTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startHint();
    });
  }

  void _startHint() {
    _holdTimer?.cancel();
    _label.forward(from: 0);
    _shake.forward(from: 0);
    _holdTimer = Timer(_holdFor, () async {
      if (!mounted) return;
      await _label.reverse();
      if (!mounted) return;
      _shake.forward(from: 0);
    });
  }

  void _handlePress() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_label.value > 0) _label.reverse();
    _shake.forward(from: 0);
    widget.onPressed();
  }

  /// هزّة ريح مخمّدة: تتلاشى مع الوقت بدل أن تدور باستمرار.
  double get _shakeAngle {
    final t = _shake.value;
    if (t == 0 || t >= 1) return 0;
    return math.sin(t * math.pi * 5) * math.pow(1 - t, 1.6) * 0.11;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _label.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      clipBehavior: Clip.antiAlias,
      shape: StadiumBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: InkWell(
        onTap: _handlePress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _label,
                builder: (context, child) => ClipRect(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: _label.value,
                    child: FadeTransition(opacity: _label, child: child),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 4, end: 6),
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _shake,
                builder: (context, child) => Transform.rotate(
                  angle: _shakeAngle,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
                child: const Icon(
                  Icons.person_search_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر دائري شفاف فوق التدرّج (رجوع) — نفس لغة أزرار شاشتَي الإنشاء والاختيار.
class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon, size: 17, color: Colors.white),
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 38, height: 38),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
