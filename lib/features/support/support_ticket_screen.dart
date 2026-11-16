import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../l10n/app_localizations.dart';

/// تفاصيل تذكرة دعم واحدة — تُفتح من «تذاكراتي» أو من إشعار `support_reply`.
///
/// الجلب عبر `get_my_support_ticket(p_id)` الذي يتحقق أن التذكرة للمستخدم
/// الحالي؛ لا تُقرأ جدول `support_tickets` مباشرة. المرفق (إن وُجد) يُعرض برابط
/// موقّع قصير العمر من بكت `support-attachments`.
class SupportTicketScreen extends StatefulWidget {
  final String ticketId;

  const SupportTicketScreen({super.key, required this.ticketId});

  @override
  State<SupportTicketScreen> createState() => _SupportTicketScreenState();
}

class _SupportTicketScreenState extends State<SupportTicketScreen> {
  static const _attachmentBucket = 'support-attachments';
  static const _attachmentTtlSeconds = 600;

  Map<String, dynamic>? _ticket;
  String? _attachmentUrl;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final rows = await Supabase.instance.client.rpc(
        'get_my_support_ticket',
        params: {'p_id': widget.ticketId},
      );
      final list = (rows as List?) ?? const [];
      if (list.isEmpty) {
        throw const PostgrestException(message: 'SUPPORT_TICKET_NOT_FOUND');
      }
      final ticket = Map<String, dynamic>.from(list.first as Map);
      final attachmentPath = ticket['attachment_path']?.toString();

      String? signedUrl;
      if (attachmentPath != null && attachmentPath.isNotEmpty) {
        try {
          signedUrl = await Supabase.instance.client.storage
              .from(_attachmentBucket)
              .createSignedUrl(attachmentPath, _attachmentTtlSeconds);
        } catch (_) {
          // فشل التوقيع لا يُسقط التذكرة — نخفي الصورة ونكمل النص والرد.
          signedUrl = null;
        }
      }

      if (!mounted) return;
      setState(() {
        _ticket = ticket;
        _attachmentUrl = signedUrl;
        _isLoading = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = RpcErrorTranslator.translate(e, l10n);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = l10n?.supportTicketLoadFailed ?? 'تعذّر تحميل التذكرة. حاول مرة أخرى.';
        _isLoading = false;
      });
    }
  }

  String _formatDateTime(Object? raw) {
    final dt = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _kindLabel(String kind, bool isArabic) {
    switch (kind) {
      case 'suggestion':
        return isArabic ? 'اقتراح' : 'Suggestion';
      case 'inquiry':
        return isArabic ? 'استفسار' : 'Inquiry';
      default:
        return isArabic ? 'شكوى' : 'Complaint';
    }
  }

  String _statusLabel(String status, AppLocalizations? l10n) {
    switch (status) {
      case 'replied':
        return l10n?.supportStatusReplied ?? 'تم الرد';
      case 'closed':
        return l10n?.supportStatusClosed ?? 'مغلقة';
      default:
        return l10n?.supportStatusOpen ?? 'قيد المراجعة';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'replied':
        return AppColors.success;
      case 'closed':
        return AppColors.lightTextSecondary;
      default:
        return AppColors.orangePrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final l10n = AppLocalizations.of(context);
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: primary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.supportTicketTitle ?? 'تفاصيل التذكرة',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.orangePrimary),
            )
          : _error != null
          ? _buildError(isDark, secondary, l10n)
          : _buildTicket(isDark, isArabic, l10n, primary, secondary),
    );
  }

  Widget _buildError(bool isDark, Color secondary, AppLocalizations? l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 46, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                height: 1.6,
                color: secondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _load,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
              ),
              child: Text(
                l10n?.retry ?? 'إعادة المحاولة',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicket(
    bool isDark,
    bool isArabic,
    AppLocalizations? l10n,
    Color primary,
    Color secondary,
  ) {
    final ticket = _ticket!;
    final status = ticket['status']?.toString() ?? 'open';
    final statusColor = _statusColor(status);
    final reply = ticket['reply_body']?.toString();
    final hasReply = reply != null && reply.trim().isNotEmpty;
    final repliedAt = ticket['replied_at'];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _chip(
                label: _statusLabel(status, l10n),
                color: statusColor,
              ),
              const SizedBox(width: 8),
              Text(
                _kindLabel(ticket['kind']?.toString() ?? 'complaint', isArabic),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  color: secondary,
                ),
              ),
              const Spacer(),
              Text(
                _formatDateTime(ticket['created_at']),
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            ticket['subject']?.toString() ?? '',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n?.supportTicketSentAt(_formatDateTime(ticket['created_at'])) ??
                'أُرسلت في ${_formatDateTime(ticket['created_at'])}',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              color: secondary,
            ),
          ),
          const SizedBox(height: 16),
          _sectionCard(
            isDark: isDark,
            title: l10n?.supportTicketYourMessage ?? 'رسالتك',
            titleColor: secondary,
            child: Text(
              ticket['body']?.toString() ?? '',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13.5,
                height: 1.7,
                color: primary,
              ),
            ),
          ),
          if (_attachmentUrl != null) ...[
            const SizedBox(height: 14),
            _sectionCard(
              isDark: isDark,
              title: l10n?.supportTicketAttachment ?? 'الصورة المرفقة',
              titleColor: secondary,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  _attachmentUrl!,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : Container(
                          height: 180,
                          alignment: Alignment.center,
                          child: const CircularProgressIndicator(
                            color: AppColors.orangePrimary,
                            strokeWidth: 2,
                          ),
                        ),
                  errorBuilder: (_, _, _) => Container(
                    height: 96,
                    alignment: Alignment.center,
                    child: Text(
                      l10n?.supportTicketAttachmentFailed ??
                          'تعذّر فتح الصورة المرفقة.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: secondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (hasReply)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n?.supportReplyLabel ?? 'رد فريق الدعم',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    reply,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5,
                      height: 1.7,
                      color: primary,
                    ),
                  ),
                  if (repliedAt != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n?.supportTicketRepliedAt(
                            _formatDateTime(repliedAt),
                          ) ??
                          'تم الرد في ${_formatDateTime(repliedAt)}',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.5,
                        color: secondary,
                      ),
                    ),
                  ],
                ],
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.schedule_rounded,
                      size: 18,
                      color: AppColors.orangePrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n?.supportTicketAwaitingReply ??
                          'رسالتك وصلت لفريق الدعم، وهنرد عليك في أقرب وقت.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        height: 1.6,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          Text(
            l10n?.supportTicketRetentionNotice ??
                'نحتفظ بالتذكرة 10 أيام بعد رد الإدارة عليها لعرض الرد، وبعدها تُحذف تلقائيًا.',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5,
              height: 1.6,
              color: secondary.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _sectionCard({
    required bool isDark,
    required String title,
    required Color titleColor,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}
