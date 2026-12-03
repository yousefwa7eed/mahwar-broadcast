import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import 'widgets/location_map_card.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/order.dart';
import '../../core/services/input_lock.dart';
import '../../core/services/location_service.dart';
import '../../core/services/order_alarm_service.dart';
import '../../core/services/sound_effects_service.dart';
import '../../core/widgets/attachments_gallery.dart';
import '../../l10n/app_localizations.dart';
import '../../core/services/app_messenger.dart';

class ProviderOfferPriceScreen extends StatefulWidget {
  final String orderId;

  const ProviderOfferPriceScreen({super.key, required this.orderId});

  @override
  State<ProviderOfferPriceScreen> createState() =>
      _ProviderOfferPriceScreenState();
}

class _ProviderOfferPriceScreenState extends State<ProviderOfferPriceScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  final _priceController = TextEditingController();
  final _timeController = TextEditingController();
  final _notesController = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  final List<XFile> _providerImages = [];

  Order? _order;
  String _serviceName = '';

  /// اشتراك حي على حالة الطلب: لو ألغاه العميل (أو انتهت مهلة الرد) والشاشة
  /// مفتوحة، لا نترك المزوّد يعبّئ عرضاً على طلب ميت.
  RealtimeChannel? _orderChannel;
  bool _leftBecauseInactive = false;

  /// عنوان موقع العطل بأسماء مفهومة — يبقى فارغاً لو تعذّر الجيوكودينغ
  /// فنعرض توجيهاً للخريطة بدل إحداثيات خام.
  String _faultAddress = '';
  bool _isLoading = true;
  bool _isSubmitting = false;

  /// هل الإجراء الجاري رفضٌ لا إرسال عرض؟ يحدد نص طبقة التجميد فقط.
  bool _isRejecting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // شاشة القرار ظهرت للمزوّد — منبّه الطلب الجديد أدّى غرضه، ولا يرنّ فوقها.
    unawaited(OrderAlarmService.instance.openDecisionScreen(widget.orderId));
    _loadOrder();
    _subscribeToOrderChanges();
  }

  @override
  void dispose() {
    OrderAlarmService.instance.closeDecisionScreen(widget.orderId);
    _orderChannel?.unsubscribe();
    _priceController.dispose();
    _timeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (source == ImageSource.camera) {
        final status = await Permission.camera.request();
        if (status.isPermanentlyDenied) {
          openAppSettings();
          return;
        }
        if (!status.isGranted) return;
      } else {
        final photos = await Permission.photos.request();
        if (!photos.isGranted && !photos.isLimited) {
          if (photos.isPermanentlyDenied) openAppSettings();
          return;
        }
      }

      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 70,
      );
      if (image != null && mounted) {
        setState(() => _providerImages.add(image));
      }
    } catch (e) {
      if (mounted) {
        AppMessenger.showToast(
          context,
          '${AppLocalizations.of(context)?.imagePickError ?? 'حدث خطأ أثناء اختيار الصورة'}: $e',
        );
      }
    }
  }

  void _removeImage(int index) {
    setState(() => _providerImages.removeAt(index));
  }

  void _showImagePickerOptions() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n?.attachImages ?? 'إرفاق صور',
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildPickerOption(
                    icon: Icons.camera_alt_rounded,
                    label: l10n?.camera ?? 'الكاميرا',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.camera);
                    },
                    isDark: isDark,
                  ),
                  _buildPickerOption(
                    icon: Icons.photo_library_rounded,
                    label: l10n?.gallery ?? 'المعرض',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.gallery);
                    },
                    isDark: isDark,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPickerOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.orangePrimary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.orangePrimary, size: 30),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadOrder() async {
    try {
      final response = await _client
          .from('orders')
          .select()
          .eq('id', widget.orderId)
          .single();

      final order = Order.fromJson(response);

      try {
        final st = await _client
            .from('service_types')
            .select('name_ar')
            .eq('id', order.serviceTypeId)
            .maybeSingle();
        _serviceName = st?['name_ar'] as String? ?? order.serviceTypeId;
      } catch (_) {}

      if (mounted) {
        setState(() {
          _order = order;
          _isLoading = false;
        });
        // الطلب قد يكون أُلغي قبل الفتح (فتح من إشعار قديم مثلاً) — نفس مسار
        // الرفض الخادمي: رسالة ودية وعودة للوحة التحكم.
        if (order.status != OrderStatus.pending) {
          _leaveBecauseInactive();
          return;
        }
      }

      unawaited(_loadFaultAddress(order));
    } catch (e) {
      if (mounted) {
        setState(() {
          _error =
              '${AppLocalizations.of(context)?.orderLoadFailed ?? 'تعذّر تحميل بيانات الطلب'}: $e';
          _isLoading = false;
        });
      }
    }
  }

  /// يجلب اسم موقع العطل بلغة التطبيق لعرضه للمزوّد بدل الإحداثيات.
  Future<void> _loadFaultAddress(Order order) async {
    if (!mounted) return;
    final localeId = Localizations.localeOf(context).languageCode;
    final address = await LocationService.instance.getAddressForLocation(
      order.latitude,
      order.longitude,
      localeId: localeId,
    );
    if (mounted && address.isNotEmpty) {
      setState(() => _faultAddress = address);
    }
  }

  /// الطلب لم يعد «بانتظار عرض سعر»: رسالة ودية واحدة وعودة للوحة التحكم.
  /// تُستدعى من الاشتراك الحي (إلغاء العميل/انتهاء المهلة) أو عند اكتشاف
  /// الحالة عند التحميل أو من خطأ ORDER_NOT_PENDING — مرة واحدة فقط.
  void _leaveBecauseInactive() {
    if (_leftBecauseInactive || !mounted) return;
    _leftBecauseInactive = true;
    AppMessenger.showToast(
      context,
      AppLocalizations.of(context)?.orderNoLongerAvailable ??
          'عذراً، هذا الطلب لم يعد متاحاً (ربما انتهت مدته)',
      background: AppColors.warning,
    );
    context.go('/home/provider');
  }

  /// يسمع لتغيّر حالة الطلب الواحد: لو غادر حالة pending (إلغاء العميل أو
  /// انتهاء مهلة الرد) لا نترك المزوّد يعبّئ عرضاً على طلب ميت. عرض المزوّد
  /// نفسه لا يمرّ من هنا لأن شاشة الإرسال تغادر فور النجاح.
  void _subscribeToOrderChanges() {
    _orderChannel = _client
        .channel('provider-offer-${widget.orderId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.orderId,
          ),
          callback: (payload) {
            if (_isSubmitting || _leftBecauseInactive) return;
            final status = Order.tryParseStatus(
              (payload.newRecord['status'] as String?) ?? '',
            );
            if (status == null || status == OrderStatus.pending) return;
            _leaveBecauseInactive();
          },
        )
        .subscribe();
  }

  /// الطلب لم يعد في حالة "بانتظار عرض سعر" (أُلغي بانتهاء المهلة، أُكّد، أو اكتمل).
  /// يعرض رسالة ودية ويعيد المزوّد إلى لوحة التحكم بدلاً من خطأ خام بالإنكليزية.
  bool _handleOrderNotPending(Object error) {
    final message = error.toString();
    if (!message.contains('ORDER_NOT_PENDING') &&
        !message.contains('NOT_ASSIGNED')) {
      return false;
    }
    _leaveBecauseInactive();
    return true;
  }

  Future<void> _submitOffer() async {
    if (_priceController.text.isEmpty) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.enterPrice ??
                'يرجى إدخال السعر المقترح',
        background: Colors.red,
      );
      return;
    }

    final price = double.tryParse(_priceController.text);
    if (price == null || price <= 0) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.enterValidPrice ??
                'يرجى إدخال سعر صحيح',
        background: Colors.red,
      );
      return;
    }

    final eta = int.tryParse(_timeController.text.trim());

    // التجميد يبدأ قبل أي رفع صور: الشاشة كلها تتوقف عن استقبال أي مدخلات
    // (بما فيها الملاحظات والرجوع) حتى ينتهي الإرسال فعلياً.
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _isRejecting = false;
    });

    final List<String> providerImageUrls = [];
    final List<String> uploadedPaths = [];

    try {
      // رفع صور المزوّد إلى التخزين إن وُجدت قبل إرسال العرض
      for (var i = 0; i < _providerImages.length; i++) {
        final image = _providerImages[i];
        final fileExt = image.path.split('.').last;
        final fileName =
            'provider_${DateTime.now().millisecondsSinceEpoch}_$i.$fileExt';
        final filePath = 'orders/${_order!.carOwnerId}/$fileName';

        await _client.storage
            .from('order-attachments')
            .upload(
              filePath,
              File(image.path),
              fileOptions: const FileOptions(
                cacheControl: '3600',
                upsert: false,
              ),
            );
        uploadedPaths.add(filePath);
        providerImageUrls.add(
          _client.storage.from('order-attachments').getPublicUrl(filePath),
        );
      }

      await InputLock.instance.run(
        () => _client.rpc(
          'provider_set_price',
          params: {
            'p_order_id': widget.orderId,
            'p_price': price,
            'p_notes': _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            'p_eta_minutes': eta,
            'p_attachments': providerImageUrls.isEmpty
                ? null
                : providerImageUrls,
          },
        ),
      );

      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.priced,
          forProvider: true,
        ),
      );

      if (mounted) {
        setState(() => _isSubmitting = false);
        AppMessenger.showToast(
          context,
          AppLocalizations.of(context)?.offerSentSuccess ??
                  'تم إرسال عرض السعر بنجاح',
          background: AppColors.success,
        );
        context.go('/home/provider');
      }
    } catch (e) {
      // تنظيف الصور المرفوعة إن فشل إرسال العرض حتى لا تبقى ملفات يتيمة
      if (uploadedPaths.isNotEmpty) {
        try {
          await _client.storage.from('order-attachments').remove(uploadedPaths);
        } catch (_) {
          // تجاهل أخطاء التنظيف (أفضل جهد)
        }
      }
      if (mounted) {
        if (_handleOrderNotPending(e)) return;
        setState(() => _isSubmitting = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  Future<void> _rejectOrder() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          AppLocalizations.of(context)?.rejectOrder ?? 'رفض الطلب',
          style: const TextStyle(fontFamily: 'Zain'),
        ),
        content: Text(
          AppLocalizations.of(context)?.rejectOrderConfirm ??
              'هل أنت متأكد من رفض هذا الطلب؟',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              AppLocalizations.of(context)?.reject ?? 'رفض',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _isRejecting = true;
    });

    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'provider_reject_order',
          params: {'p_order_id': widget.orderId},
        ),
      );

      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.rejectedByProvider,
          forProvider: true,
        ),
      );

      if (mounted) {
        AppMessenger.showToast(
          context,
          AppLocalizations.of(context)?.orderRejectedToast ??
                  'تم رفض الطلب',
          background: AppColors.error,
        );
        context.go('/home/provider');
      }
    } catch (e) {
      if (mounted) {
        if (_handleOrderNotPending(e)) return;
        setState(() => _isSubmitting = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    final page = Scaffold(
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
          l10n?.offerPrice ?? 'تقديم عرض سعر',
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

    // إرسال العرض أو الرفض إجراء نهائي: بعد الضغط تتجمّد الصفحة كلها — لا
    // كتابة ملاحظات إضافية، ولا رجوع، ولا زر ثانٍ — وتخفت شفافيتها لإيحاء
    // الانتظار حتى يصل رد الخادم.
    return PopScope(
      canPop: !_isSubmitting,
      child: AbsorbPointer(
        absorbing: _isSubmitting,
        child: Stack(
          children: [
            AnimatedOpacity(
              opacity: _isSubmitting ? 0.45 : 1,
              duration: const Duration(milliseconds: 180),
              child: page,
            ),
            if (_isSubmitting) _buildFreezeOverlay(context, isDark, l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildFreezeOverlay(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final label = _isRejecting
        ? (l10n?.rejectSendingPleaseWait ?? 'جارٍ رفض الطلب… لا تغلق التطبيق')
        : (l10n?.offerSendingPleaseWait ?? 'جارٍ إرسال العرض… لا تغلق التطبيق');
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 40),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
    final order = _order!;
    final l10n = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order Info Card - بيانات حقيقية من قاعدة البيانات
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (_serviceName.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _serviceName,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    const Spacer(),
                    Text(
                      order.statusLabel(l10n),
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.directions_car_rounded,
                      size: 20,
                      color: AppColors.orangePrimary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      order.carDisplayName,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                  ],
                ),
                if (order.notes != null && order.notes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    order.notes!,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                ],
                if (order.attachments != null &&
                    order.attachments!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    l10n?.customerPhotos ?? 'صور من العميل',
                    style: const TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.orangePrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AttachmentsGallery(urls: order.attachments!),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: Colors.grey.shade500,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _faultAddress.isNotEmpty
                            ? '${l10n?.faultLocation ?? 'موقع العطل'}: $_faultAddress'
                            : (l10n?.faultLocationOnMap ??
                                  'موقع العطل موضّح على الخريطة'),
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
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  l10n?.customerLocationMap ?? 'خريطة موقع العميل',
                  style: const TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.orangePrimary,
                  ),
                ),
                const SizedBox(height: 8),
                LocationMapCard(
                  customerLocation: LatLng(order.latitude, order.longitude),
                  orderId: widget.orderId,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Price Input
          Text(
            l10n?.proposedPriceEgp ?? 'السعر المقترح (ج.م)',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _priceController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            decoration: InputDecoration(
              hintText: l10n?.priceHintExample ?? 'مثال: 350',
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              prefixIcon: const Icon(
                Icons.payments_rounded,
                color: AppColors.orangePrimary,
              ),
              suffixText: l10n?.egp ?? 'ج.م',
              suffixStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.orangePrimary,
              ),
              filled: true,
              fillColor: isDark ? AppColors.darkCard : AppColors.lightCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 20),

          // Time Input
          Text(
            l10n?.etaMinutesLabel ?? 'الوقت المتوقع للوصول (دقيقة)',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _timeController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              hintText: l10n?.etaHintExample ?? 'مثال: 15',
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              prefixIcon: const Icon(
                Icons.access_time_rounded,
                color: AppColors.orangePrimary,
              ),
              suffixText: l10n?.min ?? 'دقيقة',
              suffixStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.orangePrimary,
              ),
              filled: true,
              fillColor: isDark ? AppColors.darkCard : AppColors.lightCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 20),

          // Notes (optional)
          Text(
            l10n?.notesToOwnerOptional ?? 'ملاحظات للمالك (اختياري)',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _notesController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: l10n?.notesHint ?? 'اكتب أي تفاصيل إضافية عن الخدمة...',
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              filled: true,
              fillColor: isDark ? AppColors.darkCard : AppColors.lightCard,
              suffixIcon: IconButton(
                icon: const Icon(
                  Icons.add_a_photo_rounded,
                  color: AppColors.orangePrimary,
                ),
                onPressed: _showImagePickerOptions,
                tooltip:
                    (AppLocalizations.of(context)?.attachImages ?? 'إرفاق صور'),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          if (_providerImages.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              l10n?.yourAttachedPhotos(_providerImages.length) ??
                  'صور مرفقة منك (${_providerImages.length})',
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _providerImages.length,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(_providerImages[index].path),
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => _removeImage(index),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 20),

          // شرط ما بعد قبول العميل: بلا اتصال/موقع لا يمكن إتمام الطلب،
          // والخادم يغلق الطلب تلقائياً بعد 30 دقيقة صمت. إعلانه هنا يسبق
          // الالتزام، لا يُفاجئ المزوّد لاحقاً.
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.orangePrimary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.wifi_tethering_rounded,
                  size: 18,
                  color: AppColors.orangePrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n?.providerStayOnlineNotice ??
                        'لازم تفضل متصل والموقع شغال — لو انقطع موقعك 7 دقايق، العميل بيتنبّه، وبعد 15 دقيقة يقدر يلغي الطلب.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Submit Button
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitOffer,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 4,
              ),
              child: _isSubmitting
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      l10n?.submitOffer ?? 'تقديم العرض',
                      style: const TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),

          // Reject Button
          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton(
              onPressed: _isSubmitting ? null : _rejectOrder,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.error),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                l10n?.rejectOrder ?? 'رفض الطلب',
                style: const TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.error,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
