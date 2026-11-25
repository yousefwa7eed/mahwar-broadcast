import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/app_messenger.dart';
import '../../../l10n/app_localizations.dart';
import 'working_hours_day_card.dart';
import 'working_hours_time_field.dart';

class _DaySchedule {
  bool isClosed;
  TimeOfDay? open;
  TimeOfDay? close;

  _DaySchedule({this.isClosed = false, this.open, this.close});
}

/// محرر جدول ساعات العمل: جدول موحّد يُطبَّق على الأيام ثم استثناءات يومية.
/// يُستخدم في شاشة الإعدادات وفي الإعداد الأولي للمزوّد الجديد.
///
/// [ctaLabel] و[onSaved] يسمحان للخطوة الأولى في الإعداد الأولي باستخدام
/// الزر نفسه للانتقال للمراجعة بدل إغلاق الشاشة.
class WorkingHoursEditor extends StatefulWidget {
  final String? ctaLabel;
  final VoidCallback? onSaved;

  /// في الإعداد الأولي نرفض حفظ جدول كل أيامه إجازة — المزوّد الجديد يجب أن
  /// يفتح يوماً واحداً على الأقل حتى يظهر فعلاً في القوائم.
  final bool requireOpenDay;

  const WorkingHoursEditor({
    super.key,
    this.ctaLabel,
    this.onSaved,
    this.requireOpenDay = false,
  });

  @override
  State<WorkingHoursEditor> createState() => _WorkingHoursEditorState();
}

class _WorkingHoursEditorState extends State<WorkingHoursEditor> {
  static const List<String> _arDays = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  static const TimeOfDay _defaultOpen = TimeOfDay(hour: 9, minute: 0);
  static const TimeOfDay _defaultClose = TimeOfDay(hour: 17, minute: 0);

  final SupabaseClient _client = Supabase.instance.client;

  bool _isLoading = true;
  bool _isSaving = false;

  TimeOfDay? _uniformOpen = _defaultOpen;
  TimeOfDay? _uniformClose = _defaultClose;

  late final Map<int, _DaySchedule> _days = {
    for (var i = 0; i < 7; i++)
      i: _DaySchedule(open: _defaultOpen, close: _defaultClose),
  };

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final response = await _client
          .from('provider_schedules')
          .select('day_of_week, open_time, close_time, is_closed')
          .eq('provider_id', userId);

      if (mounted) {
        setState(() {
          for (final row in response) {
            final day = (row['day_of_week'] as num?)?.toInt() ?? 0;
            if (day < 0 || day > 6) continue;
            final isClosed = row['is_closed'] == true;
            _days[day] = _DaySchedule(
              isClosed: isClosed,
              open: isClosed ? null : _parseDbTime(row['open_time']),
              close: isClosed ? null : _parseDbTime(row['close_time']),
            );
          }
          _uniformOpen = _mostCommonOpen();
          _uniformClose = _mostCommonClose();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  TimeOfDay? _parseDbTime(dynamic value) {
    if (value == null) return null;
    final parts = value.toString().split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _toDbTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }

  int _minutesOf(TimeOfDay t) => t.hour * 60 + t.minute;

  TimeOfDay? _mostCommonOpen() {
    final counts = <String, int>{};
    for (final day in _days.values) {
      if (day.isClosed || day.open == null) continue;
      final key = '${_minutesOf(day.open!)}';
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return _fromKey(counts);
  }

  TimeOfDay? _mostCommonClose() {
    final counts = <String, int>{};
    for (final day in _days.values) {
      if (day.isClosed || day.close == null) continue;
      final key = '${_minutesOf(day.close!)}';
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return _fromKey(counts);
  }

  TimeOfDay? _fromKey(Map<String, int> counts) {
    if (counts.isEmpty) return null;
    final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final minutes = int.tryParse(best);
    if (minutes == null) return null;
    return TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
  }

  bool _isUniform(_DaySchedule day) {
    if (day.isClosed || day.open == null || day.close == null) return false;
    if (_uniformOpen == null || _uniformClose == null) return false;
    return _minutesOf(day.open!) == _minutesOf(_uniformOpen!) &&
        _minutesOf(day.close!) == _minutesOf(_uniformClose!);
  }

  void _applyToAllDays() {
    final open = _uniformOpen;
    final close = _uniformClose;
    if (open == null || close == null) return;
    setState(() {
      for (final day in _days.values) {
        day
          ..isClosed = false
          ..open = open
          ..close = close;
      }
    });
    AppMessenger.showToast(
      context,
      AppLocalizations.of(context)?.appliedToAllDays ??
          'تم تطبيق الجدول على جميع الأيام',
    );
  }

  void _restoreDay(int index) {
    final open = _uniformOpen;
    final close = _uniformClose;
    if (open == null || close == null) return;
    setState(() {
      _days[index]!
        ..isClosed = false
        ..open = open
        ..close = close;
    });
  }

  Future<void> _pickTime(int day, {required bool isOpen}) async {
    final current = isOpen ? _days[day]!.open : _days[day]!.close;
    final picked = await _pickWithDefault(current);
    if (picked != null && mounted) {
      setState(() {
        if (isOpen) {
          _days[day]!.open = picked;
        } else {
          _days[day]!.close = picked;
        }
      });
    }
  }

  Future<void> _pickUniformTime({required bool isOpen}) async {
    final current = isOpen ? _uniformOpen : _uniformClose;
    final picked = await _pickWithDefault(current);
    if (picked != null && mounted) {
      setState(() {
        if (isOpen) {
          _uniformOpen = picked;
        } else {
          _uniformClose = picked;
        }
      });
    }
  }

  Future<TimeOfDay?> _pickWithDefault(TimeOfDay? current) {
    return showTimePicker(
      context: context,
      initialTime: current ?? _defaultOpen,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
          child: child!,
        );
      },
    );
  }

  /// يحفظ الجدول. يعيد true عند النجاح؛ و[onSaved] يقرر ما يحدث بعدها.
  Future<bool> _save() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return false;

    final l10n = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    if (widget.requireOpenDay && _days.values.every((day) => day.isClosed)) {
      _showError(
        l10n?.workingHoursAtLeastOneDay ??
            (isArabic
                ? 'افتح يوماً واحداً على الأقل حتى يظهر ورشتك في القوائم'
                : 'Open at least one day so customers can find you'),
      );
      return false;
    }

    for (final day in _days.values) {
      if (day.isClosed) continue;
      if (day.open == null || day.close == null) {
        _showError(
          l10n?.workingHoursSetTimes ??
              (isArabic
                  ? 'يرجى تحديد وقت بداية ونهاية العمل'
                  : 'Please set both open and close times'),
        );
        return false;
      }
      if (_minutesOf(day.close!) <= _minutesOf(day.open!)) {
        _showError(
          l10n?.workingHoursInvalidRange ??
              (isArabic
                  ? 'يجب أن يكون وقت البداية قبل وقت النهاية'
                  : 'Open time must be before close time'),
        );
        return false;
      }
    }

    setState(() => _isSaving = true);

    final rows = _days.entries.map((entry) {
      final day = entry.value;
      return {
        'provider_id': userId,
        'day_of_week': entry.key,
        'is_closed': day.isClosed,
        'open_time': day.isClosed ? null : _toDbTime(day.open!),
        'close_time': day.isClosed ? null : _toDbTime(day.close!),
      };
    }).toList();

    try {
      await _client
          .from('provider_schedules')
          .upsert(rows, onConflict: 'provider_id,day_of_week');

      if (!mounted) return true;
      AppMessenger.showToast(
        context,
        l10n?.savedSuccessfully ?? 'تم الحفظ بنجاح',
        background: AppColors.success,
      );
      final onSaved = widget.onSaved;
      if (onSaved != null) {
        onSaved();
      } else {
        context.pop(true);
      }
      return true;
    } catch (e) {
      if (mounted) {
        _showError(
          AppLocalizations.of(context)?.errorSaving('$e') ??
              'حدث خطأ أثناء الحفظ: $e',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    AppMessenger.showToast(context, message, background: AppColors.error);
  }

  int _todayDow() {
    final dartWeekday = DateTime.now().weekday; // 1 = Monday .. 7 = Sunday
    return dartWeekday == 7 ? 0 : dartWeekday;
  }

  String _dayName(int index, AppLocalizations? l10n) {
    final days = [
      l10n?.weekdaySunday ?? _arDays[0],
      l10n?.weekdayMonday ?? _arDays[1],
      l10n?.weekdayTuesday ?? _arDays[2],
      l10n?.weekdayWednesday ?? _arDays[3],
      l10n?.weekdayThursday ?? _arDays[4],
      l10n?.weekdayFriday ?? _arDays[5],
      l10n?.weekdaySaturday ?? _arDays[6],
    ];
    return days[index];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.orangePrimary),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.orangePrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n?.workingHoursHint ??
                      'حدد ساعات عملك — خارج هذه الساعات لن تظهر في قائمة المزودين المتاحين',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildUniformCard(isDark: isDark, l10n: l10n),
              const SizedBox(height: 20),
              Text(
                l10n?.dailyExceptions ?? 'الأيام الاستثنائية',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n?.dailyExceptionsHint ??
                    'عطّل يوماً أو عدّل وقته — باقي الأيام تتبع الجدول الموحّد',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < 7; i++) ...[
                WorkingHoursDayCard(
                  dayName: _dayName(i, l10n),
                  isToday: i == _todayDow(),
                  isClosed: _days[i]!.isClosed,
                  isUniform: _isUniform(_days[i]!),
                  canRestore: !_isUniform(_days[i]!) &&
                      _uniformOpen != null &&
                      _uniformClose != null,
                  open: _days[i]!.open,
                  close: _days[i]!.close,
                  isDark: isDark,
                  l10n: l10n,
                  onClosedChanged: (value) {
                    setState(() {
                      _days[i]!.isClosed = value;
                      if (!value && _days[i]!.open == null) {
                        _days[i]!
                          ..open = _uniformOpen
                          ..close = _uniformClose;
                      }
                    });
                  },
                  onPickOpen: () => _pickTime(i, isOpen: true),
                  onPickClose: () => _pickTime(i, isOpen: false),
                  onRestore: () => _restoreDay(i),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      widget.ctaLabel ??
                          l10n?.saveChanges ??
                          'حفظ التعديلات',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUniformCard({
    required bool isDark,
    required AppLocalizations? l10n,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.orangePrimary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.event_repeat_rounded,
                size: 18,
                color: AppColors.orangePrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n?.oneScheduleForAllDays ?? 'الجدول الموحّد لجميع الأيام',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n?.oneScheduleForAllDaysHint ??
                'حدّد موعداً واحداً وطبّقه على كل أيام الأسبوع، ثم استثنِ بعدها ما تريد',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: WorkingHoursTimeField(
                  label: l10n?.openAt ?? 'بداية العمل',
                  time: _uniformOpen,
                  isDark: isDark,
                  onTap: () => _pickUniformTime(isOpen: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: WorkingHoursTimeField(
                  label: l10n?.closeAt ?? 'نهاية العمل',
                  time: _uniformClose,
                  isDark: isDark,
                  onTap: () => _pickUniformTime(isOpen: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _uniformOpen == null || _uniformClose == null
                  ? null
                  : _applyToAllDays,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.orangePrimary,
                side: BorderSide(
                  color: AppColors.orangePrimary.withValues(alpha: 0.5),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.copy_all_rounded, size: 18),
              label: Text(
                l10n?.applyToAllDays ?? 'تطبيق على جميع الأيام',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
