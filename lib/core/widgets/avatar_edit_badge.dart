import 'package:flutter/material.dart';

/// غلاف الأفاتار القابل للتعديل: يضيف شريط تدرّج سفلي مع أيقونة قلم يظهر
/// بانزلاق ناعم بعد بناء الصفحة (وليس فوراً) — تلميح بصري أن الصورة تُعدّل.
class AvatarEditBadge extends StatefulWidget {
  final Widget child;
  final double size;
  final double borderRadius;
  final VoidCallback? onTap;

  const AvatarEditBadge({
    super.key,
    required this.child,
    required this.size,
    required this.borderRadius,
    this.onTap,
  });

  @override
  State<AvatarEditBadge> createState() => _AvatarEditBadgeState();
}

class _AvatarEditBadgeState extends State<AvatarEditBadge> {
  bool _visible = false;

  static const Duration _duration = Duration(milliseconds: 260);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            widget.child,
            if (widget.onTap != null)
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: AnimatedSlide(
                    offset: _visible ? Offset.zero : const Offset(0, 0.7),
                    duration: _duration,
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: _visible ? 1 : 0,
                      duration: _duration,
                      curve: Curves.easeOut,
                      child: Container(
                        height: widget.size * 0.32,
                        alignment: Alignment.bottomCenter,
                        padding: EdgeInsets.only(bottom: widget.size * 0.06),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(widget.borderRadius),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.5),
                            ],
                          ),
                        ),
                        child: Icon(
                          Icons.edit_rounded,
                          size: widget.size * 0.2,
                          color: Colors.white,
                        ),
                      ),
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
