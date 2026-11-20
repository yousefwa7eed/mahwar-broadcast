import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';

/// مضيف البلاطات الأساسي: OpenStreetMap العامة.
const String _tilePrimaryUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// احتياطي OSM ألماني (خوادم مجتمع OSM) — نفس مصدر البيانات والنمط بصيغة PNG،
/// يُجرَّب تلقائياً لو فشل المضيف الأساسي (حجب شبكة، تعطّل مؤقت).
///
/// CARTO استُبعدت نهائياً: بلا مفتاح صارت تُعيد صورة «API KEY REQUIRED» بحجم
/// ~2KB — شرط ترخيصها الجديد لم يعد يسمح باستخدام تطبيقات بلا مفتاح.
const String _tileFallbackUrlTemplate =
    'https://tile.openstreetmap.de/{z}/{x}/{y}.png';

/// أقصى انتظار لقراءة/كتابة بلاطة في كاش القرص. قراءة ملف محلي لا تستغرق
/// أجزاء من الثانية؛ تجاوز هذا السقف يعني أن تهيئة مجلد الكاش عالقة.
const Duration kMapCacheDeadline = Duration(seconds: 1);

/// عدد البلاطات الفاشلة (من المضيفين معاً) قبل إظهار رسالة «تعذّر تحميل
/// الخريطة». واحد أو اثنان واردان من انقطاع عارض؛ ثلاثة يعني أن الخريطة لم
/// ترسم شيئاً فعلاً.
const int kMapFailureThreshold = 3;

/// مدة بقاء سطر النسبة بعد فتح الخريطة، ثم يختفي بلا عودة حتى إعادة الفتح.
const Duration kAttributionVisibleDuration = Duration(seconds: 5);

const Duration _attributionFadeDuration = Duration(milliseconds: 700);

/// طبقة بلاطات الخرائط الموحّدة لكل شاشات التطبيق: OpenStreetMap أساسي
/// واحتياطي OSM ألماني.
///
/// تحتفظ بمزوّد بلاطات واحد طوال حياة الشاشة بدل إنشاء واحد جديد مع كل
/// إعادة بناء (كل مزوّد يفتح اتصالاته الخاصة)، وتُلِّف كاش flutter_map المدمج
/// بحرس يمنعه من تجميد الخريطة — انظر [GuardedMapCachingProvider].
///
/// ولو فشل مضيف البلاطات يُجرَّب [TileLayer.fallbackUrl] تلقائياً، ولو فشل
/// الاثنان ظهرت رسالة هادئة فوق الخريطة بزر إعادة محاولة بدل الرمادي الصامت.
class OsmTileLayer extends StatefulWidget {
  /// بطاقة المعاينة في الرئيسية تُمرَّر داخل [IgnorePointer] (كاملها تفتح
  /// الخريطة الكاملة)، فلا يصح أن يحمل زر إعادة المحاولة داخلها.
  final bool allowRetry;

  /// حقن مزوّد بلاطات من الاختبارات (شبكة وهمية أو كاش معلّق) — وإلا فهو
  /// [NetworkTileProvider] محروس.
  @visibleForTesting
  final TileProvider? tileProvider;

  const OsmTileLayer({super.key, this.allowRetry = true, this.tileProvider});

  @override
  State<OsmTileLayer> createState() => _OsmTileLayerState();
}

class _OsmTileLayerState extends State<OsmTileLayer> {
  /// يُنشأ مرة واحدة؛ TileLayer نفسه يتولّى إغلاقه عند إزالة الطبقة.
  late final TileProvider _provider =
      widget.tileProvider ??
      NetworkTileProvider(cachingProvider: GuardedMapCachingProvider());

  /// TileLayer لا يسمع لستريم أُنشئ بعد أول بناء، فنعطيه ستريماً من البداية
  /// ونمرّر عليه عند إعادة المحاولة فقط — فيُسقط المكتبة البلاطات الفاشلة
  /// ويعيد طلبها.
  final StreamController<void> _reset = StreamController<void>.broadcast();

  int _failures = 0;
  bool _showError = false;

  /// سطر «© OpenStreetMap contributors» يظهر عند فتح الخريطة ثم يخفت.
  Timer? _attributionTimer;
  bool _attributionHidden = false;

  @override
  void initState() {
    super.initState();
    _attributionTimer = Timer(kAttributionVisibleDuration, () {
      if (mounted) setState(() => _attributionHidden = true);
    });
  }

  @override
  void dispose() {
    _attributionTimer?.cancel();
    _reset.close();
    super.dispose();
  }

  void _onTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    if (_showError) return;
    _failures++;
    if (_failures >= kMapFailureThreshold) {
      setState(() => _showError = true);
    }
  }

  /// تُنادى لكل بلاطة مع كل إعادة بناء؛ نستخدمها كإشارة وصول أول بلاطة بعد
  /// الخطأ، فنُخفي الرسالة بلا حاجة لمؤقّت يراقب الشبكة.
  Widget _buildTile(BuildContext context, Widget tileWidget, TileImage tile) {
    if (_showError && tile.imageInfo != null && !tile.loadError) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // أول بلاطة ناجحة تُخفي الرسالة؛ بقية البلاطات تجد الحالة مصفّرة.
        if (!mounted || !_showError) return;
        _failures = 0;
        setState(() => _showError = false);
      });
    }
    return tileWidget;
  }

  void _retry() {
    setState(() {
      _failures = 0;
      _showError = false;
    });
    _reset.add(null);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        TileLayer(
          urlTemplate: _tilePrimaryUrlTemplate,
          fallbackUrl: _tileFallbackUrlTemplate,
          userAgentPackageName: 'com.mahwar.app',
          // بلا تلاشي: البلاطة تظهر لحظة وصولها — أي تأخير صناعي هنا يُقرأ
          // كبطء تحميل.
          tileDisplay: const TileDisplay.instantaneous(),
          tileProvider: _provider,
          reset: _reset.stream,
          errorTileCallback: _onTileError,
          tileBuilder: _buildTile,
        ),
        if (_showError)
          PositionedDirectional(
            start: 8,
            bottom: 8,
            child: _MapErrorChip(onRetry: widget.allowRetry ? _retry : null),
          ),
        // النسبة على الزاوية المقابلة لرسالة الخطأ فلا يتصادمان.
        PositionedDirectional(
          end: 6,
          bottom: 4,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _attributionHidden ? 0 : 0.62,
              duration: _attributionFadeDuration,
              curve: Curves.easeOut,
              child: const _OsmAttribution(),
            ),
          ),
        ),
      ],
    );
  }
}

/// سطر النسبة الإلزامي في ترخيص ODbL لبيانات OpenStreetMap.
///
/// نص ثابت بلا ترجمة (اسم علم)، وفوقه هالة بيضاء خفيفة فيبقى مقروءاً فوق
/// بلاطات الخريطة الفاتحة مهما كان الثيم. النقر يمرّ للخريطة.
class _OsmAttribution extends StatelessWidget {
  const _OsmAttribution();

  @override
  Widget build(BuildContext context) {
    return Text(
      '© OpenStreetMap contributors',
      textDirection: TextDirection.ltr,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 9,
        height: 1.1,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w500,
        color: Color(0xFF3C4043),
        shadows: [
          Shadow(color: Colors.white, blurRadius: 3),
          Shadow(color: Colors.white, blurRadius: 1),
        ],
      ),
    );
  }
}

/// رسالة خفيفة على زاوية الخريطة — بلا صناديق ثقيلة ولا حجب للسطح.
class _MapErrorChip extends StatelessWidget {
  final VoidCallback? onRetry;

  const _MapErrorChip({this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: (isDark ? AppColors.darkCard : AppColors.lightCard)
            .withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 16,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              l10n?.mapTilesUnavailable ?? 'تعذّر تحميل الخريطة',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onRetry,
                behavior: HitTestBehavior.opaque,
                child: Text(
                  l10n?.retry ?? 'إعادة المحاولة',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orangePrimary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// غلاف حول كاش flutter_map المدمج (ملفات على القرص عبر path_provider).
///
/// تهيئة مجلد الكاش داخل المكتبة تُنتظر في كل قراءة بلا مهلة وبلا معالجة
/// خطأ: لو فشلت مرة واحدة — path_provider لم يُرجع مسارًا، أو تعذّر إنشاء
/// المجلد — تبقى كل قراءة معلّقة إلى الأبد، فلا تظهر بلاطة في أي خريطة
/// ويبدو التطبيق كله بخريطة رمادية فارغة بلا أي خطأ ظاهر.
///
/// هنا سقف زمني على كل قراءة/كتابة، وأول فشل يعطّل الكاش لبقية الجلسة بدل
/// تعليق كل بلاطة. فقدان كاش القرص رخيص؛ تعليق الخرائط ليس كذلك.
class GuardedMapCachingProvider implements MapCachingProvider {
  GuardedMapCachingProvider({MapCachingProvider? delegate})
      : _delegate = delegate ?? BuiltInMapCachingProvider.getOrCreateInstance();

  /// حالة مشتركة: كاش معطوب واحد يُعطّل القراءة للجميع فلا يدفع كل مزوّد
  /// (شاشة خريطة) مهلة السقف من جديد.
  static bool _broken = false;

  final MapCachingProvider _delegate;

  /// للحفاظ على عزل الاختبارات عن الحالة المشتركة.
  @visibleForTesting
  static void resetForTesting() => _broken = false;

  @override
  bool get isSupported {
    if (_broken) return false;
    try {
      return _delegate.isSupported;
    } catch (_) {
      _broken = true;
      return false;
    }
  }

  @override
  Future<CachedMapTile?> getTile(String url) async {
    if (!isSupported) return null;
    try {
      return await _delegate.getTile(url).timeout(kMapCacheDeadline);
    } on CachedMapTileReadFailure {
      // بلاطة تالفة عارضة: تُجلب من الشبكة وتُكتب فوقها. لا نعطّل الكاش لها.
      return null;
    } catch (_) {
      _broken = true;
      return null;
    }
  }

  @override
  Future<void> putTile({
    required String url,
    required CachedMapTileMetadata metadata,
    Uint8List? bytes,
  }) async {
    if (!isSupported) return;
    try {
      await _delegate
          .putTile(url: url, metadata: metadata, bytes: bytes)
          .timeout(kMapCacheDeadline);
    } catch (_) {
      _broken = true;
    }
  }
}
