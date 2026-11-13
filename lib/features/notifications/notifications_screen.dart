import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/notifications/notification_cubit.dart';
import '../../core/widgets/grouped_card.dart';
import '../../core/widgets/notification_list_row.dart';
import '../../core/widgets/offline_view.dart';
import '../../core/widgets/skeletons.dart';
import '../../l10n/app_localizations.dart';
import 'notification_actions.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with SkeletonGate<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(
      runWithSkeleton(
        () => context.read<NotificationCubit>().loadNotifications(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.notifications ?? 'الإشعارات',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          BlocBuilder<NotificationCubit, NotificationsState>(
            builder: (context, state) {
              final hasUnread = state.unreadCount > 0;
              return IconButton(
                tooltip: l10n?.markAllRead ?? 'تعيين الكل كمقروء',
                onPressed: hasUnread
                    ? () => context.read<NotificationCubit>().markAllAsRead()
                    : null,
                icon: Icon(
                  Icons.mark_email_read_outlined,
                  color: hasUnread
                      ? AppColors.orangePrimary
                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                  size: 26,
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationCubit, NotificationsState>(
        builder: (context, state) {
          final cubit = context.read<NotificationCubit>();

          if (skeletonVisible ||
              (state.notifications.isEmpty && state.isLoading)) {
            return const NotificationListSkeleton();
          }

          if (state.notifications.isEmpty && state.errorCode != null) {
            return state.errorCode == NotificationCubit.errorOffline
                ? OfflineView(
                    onRetry: () => cubit.loadNotifications(force: true),
                  )
                : LoadFailedView(
                    message:
                        l10n?.notificationsLoadFailed ??
                        'تعذّر تحميل الإشعارات',
                    onRetry: () => cubit.loadNotifications(force: true),
                  );
          }

          if (state.notifications.isEmpty) {
            return GroupedCard(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              children: [
                SizedBox(
                  height: 260,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.notifications_off_rounded,
                          size: 44,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n?.noNotifications ?? 'لا توجد إشعارات',
                          style: TextStyle(
                            fontFamily: 'Zain',
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          // صفحة ← كارت كبير ← قائمة إشعارات، بنفس شكل تبويب الرئيسية.
          return RefreshIndicator(
            onRefresh: () =>
                runWithSkeleton(() => cubit.loadNotifications(force: true)),
            color: AppColors.orangePrimary,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 8, bottom: 24),
              child: GroupedCard(
                children: [
                  for (final notification in state.notifications)
                    NotificationListRow(
                      notification: notification,
                      showImage: true,
                      // معالج موحّد مع تبويبي الرئيسية: deep link خارجي /
                      // home / طلب / إشعار عام (شاشة التفاصيل).
                      onTap: () =>
                          openNotificationFromList(context, notification),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
