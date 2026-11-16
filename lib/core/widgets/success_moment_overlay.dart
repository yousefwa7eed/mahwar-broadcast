import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// بطاقة نجاح عابرة في منتصف الشاشة: تظهر بمقياس وتلاشٍ، تبقى ثانيتين
/// (أو المدة الممرّرة)، ثم تختفي وحدها ويُكمل الاستدعاء.
///
/// تُدرَج في `rootOverlay` لتظل ظاهرة حتى لو أُغلقت الورقة/الشاشة التي
/// أطلقتها. نصها يأتي من المستدعي (لا تعتمد على Localizations هنا).
class SuccessMomentOverlay {
  SuccessMomentOverlay._();

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? body,
    Duration duration = const Duration(seconds: 2),
    IconData icon = Icons.check_rounded,
    Color accent = AppColors.success,
  }) {
    final overlay = Overlay.of(context, rootOverlay: true);
    final completer = Completer<void>();
    var removed = false;
    late final OverlayEntry entry;

    void remove() {
      if (removed) return;
      removed = true;
      entry.remove();
      if (!completer.isCompleted) completer.complete();
    }

    entry = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: Material(
            type: MaterialType.transparency,
            child: Center(
              child: _SuccessMomentCard(
                title: title,
                body: body,
                duration: duration,
                icon: icon,
                accent: accent,
                onDone: remove,
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    return completer.future;
  }
}

class _SuccessMomentCard extends StatefulWidget {
  final String title;
  final String? body;
  final Duration duration;
  final IconData icon;
  final Color accent;
  final VoidCallback onDone;

  const _SuccessMomentCard({
    required this.title,
    required this.body,
    required this.duration,
    required this.icon,
    required this.accent,
    required this.onDone,
  });

  @override
  State<_SuccessMomentCard> createState() => _SuccessMomentCardState();
}

class _SuccessMomentCardState extends State<_SuccessMomentCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone();
      });
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.12, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );
    _scale = Tween<double>(begin: 0.94, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.2, curve: Curves.easeOutBack),
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 36),
          padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(widget.icon, size: 32, color: widget.accent),
              ),
              const SizedBox(height: 16),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              if (widget.body != null) ...[
                const SizedBox(height: 8),
                Text(
                  widget.body!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.6,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
