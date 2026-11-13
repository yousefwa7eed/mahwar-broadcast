import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../l10n/app_localizations.dart';
import '../price_revision_params.dart';
import '../../../core/services/app_messenger.dart';

/// نافذة «طلب تعديل السعر» التي يفتحها المزوّد بعد الكشف على العطل.
///
/// النص (السبب) إلزامي والصور اختيارية (حتى 5) — القرار المنتج: المزوّد الذي
/// لا يستطيع التصوير يجب ألّا يُمنع من التوثيق، والخادم يتحقق من الاثنين مجدداً.
Future<bool> showProviderPriceChangeSheet(
  BuildContext context, {
  required String orderId,
  required String ownerId,
  required double currentPrice,
  required String currency,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ProviderPriceChangeSheet(
      orderId: orderId,
      ownerId: ownerId,
      currentPrice: currentPrice,
      currency: currency,
    ),
  );
  return result ?? false;
}

class ProviderPriceChangeSheet extends StatefulWidget {
  final String orderId;
  final String ownerId;
  final double currentPrice;
  final String currency;

  const ProviderPriceChangeSheet({
    super.key,
    required this.orderId,
    required this.ownerId,
    required this.currentPrice,
    required this.currency,
  });

  @override
  State<ProviderPriceChangeSheet> createState() =>
      _ProviderPriceChangeSheetState();
}

class _ProviderPriceChangeSheetState extends State<ProviderPriceChangeSheet> {
  final SupabaseClient _client = Supabase.instance.client;
  final _priceController = TextEditingController();
  final _reasonController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _images = [];
  bool _isSubmitting = false;

  @override
  void dispose() {
    _priceController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  void _notify(String message, {bool isError = true}) {
    AppMessenger.showToast(
      context,
      message,
      background: isError ? AppColors.error : AppColors.success,
    );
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
      final image = await _picker.pickImage(source: source, imageQuality: 70);
      if (image != null && mounted) setState(() => _images.add(image));
    } catch (_) {
      if (mounted) {
        _notify(
          AppLocalizations.of(context)?.imagePickError ??
              'حدث خطأ أثناء اختيار الصورة',
        );
      }
    }
  }

  void _showImageOptions() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _pickerOption(
                sheetContext,
                icon: Icons.camera_alt_rounded,
                label: l10n?.camera ?? 'الكاميرا',
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.camera);
                },
              ),
              _pickerOption(
                sheetContext,
                icon: Icons.photo_library_rounded,
                label: l10n?.gallery ?? 'المعرض',
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pickerOption(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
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

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final price = double.tryParse(_priceController.text.trim());

    if (!isValidRevisionPrice(price, widget.currentPrice)) {
      _notify(
        l10n?.priceChangeInvalidNewPrice ??
            'أدخل سعراً صحيحاً ومختلفاً عن السعر الحالي.',
      );
      return;
    }
    if (!isValidRevisionReason(_reasonController.text)) {
      _notify(
        l10n?.rpcErrorInvalidRevisionReason ??
            'اكتب سببًا واضحًا للتعديل (3 أحرف على الأقل).',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final urls = <String>[];
    final uploadedPaths = <String>[];
    try {
      for (var i = 0; i < _images.length; i++) {
        final image = _images[i];
        final ext = image.path.split('.').last;
        final path = priceRevisionAttachmentPath(
          ownerId: widget.ownerId,
          index: i,
          extension: ext,
        );
        await _client.storage.from('order-attachments').upload(
          path,
          File(image.path),
          fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
        );
        uploadedPaths.add(path);
        urls.add(_client.storage.from('order-attachments').getPublicUrl(path));
      }

      await _client.rpc(
        'provider_request_price_change',
        params: buildProviderPriceChangeParams(
          orderId: widget.orderId,
          newPrice: price!,
          reason: _reasonController.text,
          attachments: urls,
        ),
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      // تنظيف الصور المرفوعة إن فشل الطلب — لا تبقى ملفات يتيمة في التخزين.
      if (uploadedPaths.isNotEmpty) {
        try {
          await _client.storage.from('order-attachments').remove(uploadedPaths);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _notify(RpcErrorTranslator.translate(e, l10n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: textSecondary.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n?.priceChangeRequestTitle ?? 'طلب تعديل السعر',
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n?.priceChangeCurrentPrice(
                        widget.currentPrice.toStringAsFixed(0),
                        widget.currency,
                      ) ??
                      'السعر الحالي: ${widget.currentPrice.toStringAsFixed(0)} ${widget.currency}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  enabled: !_isSubmitting,
                  decoration: InputDecoration(
                    labelText:
                        l10n?.priceChangeNewPriceLabel ?? 'السعر الجديد',
                    labelStyle: TextStyle(fontFamily: 'Cairo', color: textSecondary),
                    suffixText: widget.currency,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.orangePrimary,
                      ),
                    ),
                  ),
                  style: TextStyle(fontFamily: 'Cairo', color: textPrimary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reasonController,
                  maxLines: 3,
                  maxLength: 600,
                  enabled: !_isSubmitting,
                  decoration: InputDecoration(
                    labelText: l10n?.priceChangeReasonLabel ?? 'سبب التعديل',
                    hintText: l10n?.priceChangeReasonHint,
                    labelStyle: TextStyle(fontFamily: 'Cairo', color: textSecondary),
                    hintStyle: TextStyle(fontFamily: 'Cairo', color: textSecondary),
                    alignLabelWithHint: true,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.orangePrimary,
                      ),
                    ),
                  ),
                  style: TextStyle(fontFamily: 'Cairo', color: textPrimary),
                ),
                Text(
                  l10n?.priceChangePhotosHint ??
                      'أضف صوراً للعطل (اختياري، حتى 5 صور)',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount:
                        _images.length +
                        (_images.length < maxPriceRevisionAttachments ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      if (index >= _images.length) {
                        return GestureDetector(
                          onTap: _isSubmitting ? null : _showImageOptions,
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.orangePrimary.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                            child: const Icon(
                              Icons.add_a_photo_rounded,
                              color: AppColors.orangePrimary,
                            ),
                          ),
                        );
                      }
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              File(_images[index].path),
                              width: 76,
                              height: 76,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: GestureDetector(
                              onTap: _isSubmitting
                                  ? null
                                  : () => setState(
                                      () => _images.removeAt(index),
                                    ),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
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
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orangePrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            l10n?.priceChangeSubmit ?? 'إرسال طلب التعديل',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
