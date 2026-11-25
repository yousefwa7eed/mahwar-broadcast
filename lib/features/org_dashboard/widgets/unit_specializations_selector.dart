import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/service_type.dart';
import '../../../core/services/service_type_directory.dart';

/// اختيار تخصصات وحدة من جدول `service_types` (نفس خدمات المنصة).
/// يُستخدم في إنشاء/تعديل وحدة.
class UnitSpecializationsSelector extends StatelessWidget {
  final List<String> selectedIds;
  final ValueChanged<List<String>> onChanged;
  final bool isArabic;

  const UnitSpecializationsSelector({
    super.key,
    required this.selectedIds,
    required this.onChanged,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final services = ServiceTypeDirectory.instance.all;
    if (services.isEmpty) {
      return Text(
        isArabic ? 'تخصصات الخدمة تُحمَّل عند فتح الشاشة.' : 'Loading services…',
        style: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: services.map((service) {
        final id = service.id;
        final isSelected = selectedIds.contains(id);
        return FilterChip(
          label: Text(_label(service)),
          selected: isSelected,
          selectedColor: AppColors.orangePrimary,
          checkmarkColor: Colors.white,
          backgroundColor: Colors.grey.withValues(alpha: 0.1),
          labelStyle: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.white : null,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected
                  ? AppColors.orangePrimary
                  : Colors.grey.withValues(alpha: 0.3),
            ),
          ),
          onSelected: (selected) {
            final updated = List<String>.from(selectedIds);
            if (selected) {
              updated.add(id);
            } else {
              updated.remove(id);
            }
            onChanged(updated);
          },
        );
      }).toList(),
    );
  }

  String _label(ServiceType service) => service.name(isArabic);
}
