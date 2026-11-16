import 'package:flutter/material.dart';

import '../../../core/services/app_version.dart';

class SplashVersionWidget extends StatelessWidget {
  /// يُمرَّر صراحةً في الاختبارات فقط؛ في التطبيق يقرأ من [AppVersion].
  final String? versionText;
  const SplashVersionWidget({super.key, this.versionText});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppVersion.instance.label,
      builder: (context, version, _) {
        final text = versionText ?? version;
        if (text.isEmpty) return const SizedBox.shrink();
        return Text(
          text,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade600,
            letterSpacing: 0.8,
          ),
        );
      },
    );
  }
}
