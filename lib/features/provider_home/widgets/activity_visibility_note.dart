import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// سطر مؤقت أسفل زر «حالة النشاط»: «ظاهر للعملاء» أو «جاهز، لكن غير متاح».
///
/// مصدره زر النشاط نفسه — يظهر عند فتح الرئيسية وعند كل تبديل، ويختفي بعد
/// [holdFor] فلا يبقى نص دائم مكرر للزر. الانتقال بحجم وتلاشي حتى لا تقفز
/// الصفحة تحته.
class ActivityVisibilityNote extends StatefulWidget {
  final bool isOnline;
  final Duration holdFor;

  const ActivityVisibilityNote({
    super.key,
    required this.isOnline,
    this.holdFor = const Duration(seconds: 5),
  });

  @override
  State<ActivityVisibilityNote> createState() => _ActivityVisibilityNoteState();
}

class _ActivityVisibilityNoteState extends State<ActivityVisibilityNote> {
  Timer? _timer;

  // يبدأ مخفيًا ويظهر في أول إطار حتى يمرّ الانتقال بالظهور كما بالاختفاء.
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _visible = true);
      _scheduleHide();
    });
  }

  @override
  void didUpdateWidget(covariant ActivityVisibilityNote oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isOnline != widget.isOnline) {
      _visible = true;
      _scheduleHide();
    }
  }

  void _scheduleHide() {
    _timer?.cancel();
    _timer = Timer(widget.holdFor, () {
      if (!mounted) return;
      setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final online = widget.isOnline;
    final tint = online ? AppColors.success : AppColors.warning;

    return Semantics(
      liveRegion: true,
      child: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SizeTransition(
            sizeFactor: animation,
            alignment: AlignmentDirectional.topStart,
            child: child,
          ),
        ),
        child: !_visible
            ? const SizedBox(width: double.infinity, key: ValueKey('hidden'))
            : Padding(
                key: ValueKey<bool>(online),
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tint.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        online
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_outlined,
                        size: 16,
                        color: tint,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          online
                              ? (l10n?.readinessVisibleLabel ?? 'ظاهر للعملاء')
                              : (l10n?.readinessReadyOfflineLabel ??
                                    'جاهز، لكن غير متاح'),
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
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
