import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/profile_cubit.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/services/app_messenger.dart';
import '../../../l10n/app_localizations.dart';

/// شبكة الأفاتارات المتاحة للدور الحالي؛ الحفظ فوري عند الاختيار.
/// تأخذ الصورة الحالية من [ProfileCubit] بدل استعلام إضافي.
class AvatarPickerGrid extends StatefulWidget {
  const AvatarPickerGrid({
    super.key,
    required this.role,
    this.initialAvatarId,
    this.onSaved,
  });

  final String role;
  final String? initialAvatarId;
  final VoidCallback? onSaved;

  @override
  State<AvatarPickerGrid> createState() => _AvatarPickerGridState();
}

class _AvatarPickerGridState extends State<AvatarPickerGrid> {
  late String? _selectedAvatarId = widget.initialAvatarId;

  /// ذيل طابور كتابة الخادم: كل حفظ ينتظر الذي قبله حتى لا يصل طلب قديم
  /// بعد طلب أحدث ويقلب الصورة على الخادم لاختيار سابق.
  Future<void> _writeTail = Future.value();

  @override
  void didUpdateWidget(covariant AvatarPickerGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    // الملف الشخصي قد يصل بعد بناء الشبكة؛ نلتقط الاختيار أول مرة فقط.
    if (_selectedAvatarId == null &&
        widget.initialAvatarId != oldWidget.initialAvatarId) {
      _selectedAvatarId = widget.initialAvatarId;
    }
  }

  /// الحفظ تفاؤلي: الشبكة والـ [ProfileCubit] يتحدثان فورًا (فتتغير الصورة
  /// في كل مكان بلا انتظار)، وكتابة `profiles` تُنفَّذ في الخلفية بالترتيب.
  /// إن فشلت الكتابة نرجع للصورة السابقة ونُظهر رسالة — فقط إذا لم يختر
  /// المستخدم صورة أحدث أثناء الانتظار.
  Future<void> _saveAvatar(String avatarId) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    final cubit = context.read<ProfileCubit>();
    final l10n = AppLocalizations.of(context);
    final state = cubit.state;
    final previous = state is ProfileLoaded ? state.profile.avatarId : null;

    _selectedAvatarId = avatarId;
    if (mounted) setState(() {});
    if (state is ProfileLoaded) {
      cubit.updateProfile(state.profile.withAvatar(avatarId));
    }
    // الشاشة المخصصة تُغلق فورًا؛ الكتابة تكمل في الخلفية.
    widget.onSaved?.call();

    final saved = await _enqueueWrite(client, userId, avatarId);
    if (saved) return;

    // فشل محاولة تجاوزها اختيار أحدث: لا تراجع ولا رسالة (الأحدث هو المهم).
    final current = cubit.state;
    if (current is! ProfileLoaded || current.profile.avatarId != avatarId) {
      return;
    }
    cubit.updateProfile(current.profile.withAvatar(previous));
    AppMessenger.showText(
      l10n?.avatarSaveFailed ?? 'تعذّر حفظ الصورة، حاول مرة أخرى',
    );
  }

  Future<bool> _enqueueWrite(
    SupabaseClient client,
    String userId,
    String avatarId,
  ) {
    final completer = Completer<bool>();
    _writeTail = _writeTail.then((_) async {
      try {
        await client
            .from('profiles')
            .update({'avatar_id': avatarId}).eq('id', userId);
        completer.complete(true);
      } catch (_) {
        completer.complete(false);
      }
    });
    return completer.future;
  }

  Widget _buildAvatar(AvatarOption avatar, bool isSelected) {
    return GestureDetector(
      onTap: () {
        if (isSelected) return;
        unawaited(_saveAvatar(avatar.id));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          gradient: avatar.gradient,
          shape: BoxShape.circle,
          border: isSelected
              ? Border.all(color: AppColors.orangePrimary, width: 2)
              : null,
          boxShadow: [
            BoxShadow(
              color: avatar.gradient.colors.first
                  .withValues(alpha: isSelected ? 0.3 : 0.14),
              blurRadius: isSelected ? 8 : 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            avatar.emoji,
            style: const TextStyle(fontSize: 20),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avatars = AvatarConfig.getAvatarsForRole(widget.role);

    return Material(
      color: isDark ? AppColors.darkCard : AppColors.lightCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final avatar in avatars)
              _buildAvatar(avatar, _selectedAvatarId == avatar.id),
          ],
        ),
      ),
    );
  }
}
