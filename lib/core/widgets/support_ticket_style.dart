import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// عناصر شكل التذكرة الموحّد لتذاكر الدعم: كارت أبيض بإطار وختم مائل وفاصل
/// مثقّب — نفس عائلة تذكرة الشكوى ضد المزوّد.

/// ختم مائل (شكوى/تم الرد/قيد المراجعة) — إطار بلون الحالة ونص عريض موزّع.
class TicketStamp extends StatelessWidget {
  const TicketStamp({
    super.key,
    required this.label,
    required this.color,
    this.fontSize = 11,
  });

  final String label;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.07,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: fontSize >= 11 ? 10 : 8,
          vertical: fontSize >= 11 ? 4 : 3,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 1.4),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// فاصل التذكرة المثقّب: خط منقّط بنصف دائرتين في الطرفين بلون الخلفية، فيبدو
/// الكارت تذكرة مقطوعة من الجنب بدل كارت عادي.
class TicketPerforation extends StatelessWidget {
  const TicketPerforation({
    super.key,
    required this.lineColor,
    required this.notchColor,
    this.height = 18,
  });

  final Color lineColor;
  final Color notchColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _PerforationPainter(lineColor: lineColor, notchColor: notchColor),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter({
    required this.lineColor,
    required this.notchColor,
  });

  final Color lineColor;
  final Color notchColor;

  static const double _notchRadius = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 1.3;

    const dash = 6.0;
    const gap = 5.0;
    var x = _notchRadius + 6;
    final end = size.width - _notchRadius - 6;
    while (x < end) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, end), y),
        line,
      );
      x += dash + gap;
    }

    final notch = Paint()..color = notchColor;
    canvas.drawCircle(Offset(0, y), _notchRadius, notch);
    canvas.drawCircle(Offset(size.width, y), _notchRadius, notch);
  }

  @override
  bool shouldRepaint(_PerforationPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.notchColor != notchColor;
}

/// ترويسة التذكرة: أيقونة النوع داخل مربّع ملوّن، ثم «تذكرة شكوى · محور»،
/// ثم الختم على الطرف الآخر.
class TicketTopBar extends StatelessWidget {
  const TicketTopBar({
    super.key,
    required this.kind,
    required this.isArabic,
    required this.stamp,
    this.iconSize = 18,
  });

  final String kind;
  final bool isArabic;
  final Widget stamp;
  final double iconSize;

  String get _kindLabel {
    switch (kind) {
      case 'suggestion':
        return isArabic ? 'اقتراح' : 'Suggestion';
      case 'inquiry':
        return isArabic ? 'استفسار' : 'Inquiry';
      default:
        return isArabic ? 'شكوى' : 'Complaint';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final color = ticketKindColor(kind);

    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(iconSize >= 18 ? 7 : 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(iconSize >= 18 ? 10 : 9),
          ),
          child: Icon(ticketKindIcon(kind), size: iconSize, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            isArabic ? 'تذكرة $_kindLabel · محور' : '$_kindLabel ticket · Mahwar',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: secondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        stamp,
      ],
    );
  }
}

/// زخرفة كارت التذكرة الموحّدة — نفس عائلة تذكرة الشكوى ضد المزوّد.
BoxDecoration ticketCardDecoration({required bool isDark}) {
  return BoxDecoration(
    color: isDark ? AppColors.darkCard : Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(
      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
        blurRadius: 14,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

IconData ticketKindIcon(String kind) {
  switch (kind) {
    case 'suggestion':
      return Icons.lightbulb_outline_rounded;
    case 'inquiry':
      return Icons.help_outline_rounded;
    default:
      return Icons.flag_rounded;
  }
}

Color ticketKindColor(String kind) {
  switch (kind) {
    case 'suggestion':
      return AppColors.orangePrimary;
    case 'inquiry':
      return AppColors.sosBlue;
    default:
      return AppColors.error;
  }
}