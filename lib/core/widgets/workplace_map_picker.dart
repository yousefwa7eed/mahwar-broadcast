import 'package:flutter/material.dart';

import '../../features/service_request/widgets/location_picker_widget.dart';
import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../services/location_service.dart';
import 'package:latlong2/latlong.dart';

/// الموقع المختار لورشة المزوّد (الإحداثيات + عنوان نصي اختياري).
class WorkplaceLocation {
  final double latitude;
  final double longitude;
  final String? address;

  const WorkplaceLocation({
    required this.latitude,
    required this.longitude,
    this.address,
  });
}

/// منتقي موقع الورشة — خريطة كاملة داخل ورقة سفلية، يختار المزوّد مكان ورشته
/// (الذي يظهر على خريطة الخدمات) ويؤكده. يعيد null عند الإلغاء.
///
/// يُستخدم في تسجيل المزوّد وتعديل بيانات الورشة. العنوان النصي يُشتق من
/// الجيوكودينغ بعد التأكيد؛ فشله لا يمنع الحفظ (يُحفظ الإحداثيات وحدها).
Future<WorkplaceLocation?> showWorkplaceMapPicker(
  BuildContext context, {
  double? initialLatitude,
  double? initialLongitude,
}) {
  return showModalBottomSheet<WorkplaceLocation>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _WorkplacePickerSheet(
      initialLatitude: initialLatitude,
      initialLongitude: initialLongitude,
    ),
  );
}

class _WorkplacePickerSheet extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;

  const _WorkplacePickerSheet({
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  State<_WorkplacePickerSheet> createState() => _WorkplacePickerSheetState();
}

class _WorkplacePickerSheetState extends State<_WorkplacePickerSheet> {
  late LatLng _selected;
  bool _isConfirming = false;

  @override
  void initState() {
    super.initState();
    final lat = widget.initialLatitude;
    final lng = widget.initialLongitude;
    _selected = (lat != null && lng != null && (lat != 0 || lng != 0))
        ? LatLng(lat, lng)
        : const LatLng(30.0444, 31.2357);
  }

  Future<void> _confirm() async {
    if (_isConfirming) return;
    setState(() => _isConfirming = true);

    String? address;
    try {
      final localeId = Localizations.localeOf(context).languageCode;
      final text = await LocationService.instance.getAddressForLocation(
        _selected.latitude,
        _selected.longitude,
        localeId: localeId,
      );
      address = text.isEmpty ? null : text;
    } catch (_) {
      address = null;
    }

    if (!mounted) return;
    Navigator.of(context).pop(
      WorkplaceLocation(
        latitude: _selected.latitude,
        longitude: _selected.longitude,
        address: address,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n?.providerWorkplacePick ?? 'حدد موقع الورشة على الخريطة',
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n?.providerWorkplaceBody ??
                  'ده المكان اللي هيظهر على خريطة الخدمات، والعميل هيتوجه له.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                height: 1.6,
                color: secondary,
              ),
            ),
            const SizedBox(height: 12),
            LocationPickerWidget(
              initialLocation: _selected,
              autoLocate: true,
              onLocationChanged: (value) => _selected = value,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isConfirming ? null : _confirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orangePrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isConfirming
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        l10n?.providerWorkplaceConfirm ?? 'تأكيد موقع الورشة',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
