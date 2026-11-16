import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/input_lock.dart';

/// يمنع كل اللمسات على التطبيق ما دام هناك إجراء طلب قيد التنفيذ، ويُظهر
/// خيط تقدّم رفيعاً في الأعلى بدل تجميد صامت بلا سبب واضح.
class InputLockScope extends StatelessWidget {
  final Widget child;

  const InputLockScope({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: InputLock.instance.locked,
      builder: (context, locked, child) {
        return Stack(
          children: [
            AbsorbPointer(absorbing: locked, child: child!),
            if (locked)
              const PositionedDirectional(
                top: 0,
                start: 0,
                end: 0,
                child: LinearProgressIndicator(
                  minHeight: 2.5,
                  color: AppColors.orangePrimary,
                  backgroundColor: Colors.transparent,
                ),
              ),
          ],
        );
      },
      child: child,
    );
  }
}
