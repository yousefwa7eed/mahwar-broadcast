import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/models/provider_review.dart';
import '../../../l10n/app_localizations.dart';

/// آراء العملاء على لوحة المزوّد: متوسط التقييم وعدد التقييمات وأحدث
/// تعليقات (حتى ثلاثة). عند غياب الآراء نعرض نصيحة هادئة تحثّ المزوّد على
/// إتمام طلباته وطلب التقييم بدل مساحة فارغة بلا معنى.
class ProviderReviewsCard extends StatelessWidget {
  final double average;
  final int ratingCount;
  final List<ProviderReview> reviews;
  final bool isLoading;
  final bool failed;
  final VoidCallback onRetry;
  final VoidCallback? onViewAll;

  const ProviderReviewsCard({
    super.key,
    required this.average,
    required this.ratingCount,
    required this.reviews,
    required this.isLoading,
    required this.failed,
    required this.onRetry,
    this.onViewAll,
  });

  static const int _maxShown = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n?.providerReviewsTitle ?? 'آراء العملاء',
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
            if (onViewAll != null && ratingCount > 0)
              TextButton(
                onPressed: onViewAll,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.orangePrimary,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  l10n?.viewAll ?? 'عرض الكل',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: _buildBody(context, l10n, isDark),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations? l10n,
    bool isDark,
  ) {
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.all(26),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: AppColors.orangePrimary,
            ),
          ),
        ),
      );
    }

    if (failed) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.cloud_off_rounded, size: 30, color: secondary),
            const SizedBox(height: 8),
            Text(
              l10n?.providerReviewsLoadFailed ?? 'تعذّر تحميل التقييمات',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                color: secondary,
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.orangePrimary,
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                l10n?.retry ?? 'إعادة المحاولة',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final shown = reviews.take(_maxShown).toList();

    if (ratingCount <= 0 && shown.isEmpty) {
      return _EmptyAdvice(l10n: l10n, isDark: isDark);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              Text(
                average.toStringAsFixed(1),
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  height: 1,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: List.generate(
                        5,
                        (index) => Icon(
                          index < average.round()
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          size: 17,
                          color: index < average.round()
                              ? AppColors.notifRating
                              : secondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$ratingCount ${l10n?.providerRatingsStat ?? 'تقييم'}',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < shown.length; i++) ...[
          Divider(
            height: 1,
            thickness: 1,
            indent: 54,
            endIndent: 12,
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
          _ReviewRow(review: shown[i], isDark: isDark, l10n: l10n),
        ],
      ],
    );
  }
}

class _EmptyAdvice extends StatelessWidget {
  final AppLocalizations? l10n;
  final bool isDark;

  const _EmptyAdvice({required this.l10n, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFFEFA36B).withValues(alpha: 0.85),
                        const Color(0xFFD97B36).withValues(alpha: 0.85),
                      ]
                    : const [Color(0xFFEFA36B), Color(0xFFD97B36)],
              ),
            ),
            child: const Icon(
              Icons.campaign_outlined,
              size: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.providerReviewsEmptyAdviceTitle ??
                      'خلي العملاء يلاقوك',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n?.providerReviewsEmptyAdviceBody ??
                      'كمّل أول طلب واطلب من العميل يقيّمك. التقييمات والتعليقات هي اللي بتخلي العميل الجديد يختارك.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    height: 1.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  final ProviderReview review;
  final bool isDark;
  final AppLocalizations? l10n;

  const _ReviewRow({
    required this.review,
    required this.isDark,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final reviewer = (review.reviewerName ?? '').isNotEmpty
        ? review.reviewerName!
        : (l10n?.providerReviewAnonymous ?? 'عميل محور');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarWidget(
            avatarId: review.reviewerAvatarId,
            role: 'car_owner',
            size: 32,
            photoUrl: review.reviewerAvatarUrl,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        reviewer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      ),
                    ),
                    if (review.createdAt != null)
                      Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(review.createdAt!.toLocal()),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10.5,
                          color: secondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: List.generate(
                    5,
                    (index) => Icon(
                      index < review.rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 13,
                      color: index < review.rating
                          ? AppColors.notifRating
                          : secondary,
                    ),
                  ),
                ),
                if (review.hasComment) ...[
                  const SizedBox(height: 5),
                  Text(
                    review.comment!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      height: 1.5,
                      color: secondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
