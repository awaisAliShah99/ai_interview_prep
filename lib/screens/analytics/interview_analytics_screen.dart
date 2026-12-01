import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/models/interview_analytics.dart';
import '../../core/services/interview_history_service.dart';
import '../../widgets/stat_card.dart';
import '../history/interview_history_screen.dart';

class InterviewAnalyticsScreen extends StatefulWidget {
  const InterviewAnalyticsScreen({super.key});

  @override
  State<InterviewAnalyticsScreen> createState() =>
      _InterviewAnalyticsScreenState();
}

class _InterviewAnalyticsScreenState extends State<InterviewAnalyticsScreen> {
  final InterviewHistoryService _historyService = InterviewHistoryService();
  late Future<QuerySnapshot<Map<String, dynamic>>> _analyticsFuture;

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  void _loadAnalytics() {
    _analyticsFuture = _historyService.getInterviewHistoryForAnalytics();
  }

  void _retry() {
    setState(_loadAnalytics);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Interview Analytics')),
      body: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
        future: _analyticsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _AnalyticsMessage(
              icon: Icons.error_outline,
              message: 'Unable to load interview analytics.',
              actionLabel: 'Retry',
              onAction: _retry,
            );
          }

          final documents = snapshot.data?.docs ?? [];
          if (documents.isEmpty) {
            return _AnalyticsMessage(
              icon: Icons.insights_outlined,
              message: 'Save an interview to see your performance analytics.',
              actionLabel: 'View Interview History',
              onAction: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (context) => const InterviewHistoryScreen(),
                  ),
                );
              },
            );
          }

          final analytics = InterviewAnalytics.fromDocuments(
            documents.map((document) => document.data()),
          );
          return _AnalyticsContent(analytics: analytics);
        },
      ),
    );
  }
}

class _AnalyticsContent extends StatelessWidget {
  const _AnalyticsContent({required this.analytics});

  final InterviewAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth =
            (constraints.maxWidth < 900 ? constraints.maxWidth : 900) - 40;
        final columns = contentWidth >= 740 ? 4 : 2;
        final cardWidth = (contentWidth - (columns - 1) * 12) / columns;

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Performance Overview',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: cardWidth,
                          child: StatCard(
                            title: 'Saved Interviews',
                            value: '${analytics.totalSavedInterviews}',
                            icon: Icons.record_voice_over_outlined,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: StatCard(
                            title: 'Average Score',
                            value: _formatScore(analytics.averageOverallScore),
                            icon: Icons.trending_up,
                            color: Colors.purple,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: StatCard(
                            title: 'Evaluated Questions',
                            value: '${analytics.totalEvaluatedQuestions}',
                            icon: Icons.quiz_outlined,
                            color: AppColors.success,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: StatCard(
                            title: 'Best Interview',
                            value: _formatScore(analytics.bestInterviewScore),
                            icon: Icons.emoji_events_outlined,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _ChartCard(
                      title: 'Score Progress',
                      subtitle: 'Overall score by interview date',
                      child: _buildProgressChart(context),
                    ),
                    const SizedBox(height: 16),
                    _ChartCard(
                      title: 'Recent Interview Comparison',
                      subtitle: 'Your five most recent scored interviews',
                      child: _buildComparisonChart(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressChart(BuildContext context) {
    final points = analytics.scoreProgress;
    if (points.length < 2) {
      return const _InsufficientDataMessage(
        message: 'At least two dated, scored interviews are needed.',
      );
    }

    var minX = points.first.date.millisecondsSinceEpoch.toDouble();
    var maxX = points.last.date.millisecondsSinceEpoch.toDouble();
    if (minX == maxX) {
      minX -= 1000;
      maxX += 1000;
    }

    final interval = (maxX - minX) / 3;
    final spots = points
        .map(
          (point) =>
              FlSpot(point.date.millisecondsSinceEpoch.toDouble(), point.score),
        )
        .toList();

    return SizedBox(
      height: 245,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: 0,
          maxY: 10,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 2,
            getDrawingHorizontalLine: (value) => FlLine(
              color: AppColors.textSecondary.withValues(alpha: 0.12),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 2,
                reservedSize: 32,
                getTitlesWidget: (value, meta) =>
                    Text(value.toInt().toString(), style: _axisTextStyle),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: interval,
                reservedSize: 34,
                getTitlesWidget: (value, meta) {
                  final date = DateTime.fromMillisecondsSinceEpoch(
                    value.toInt(),
                  );
                  return SideTitleWidget(
                    meta: meta,
                    space: 6,
                    child: Text(
                      MaterialLocalizations.of(context).formatShortDate(date),
                      style: _axisTextStyle,
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: false,
              color: AppColors.primary,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: AppColors.primary.withValues(alpha: 0.1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonChart(BuildContext context) {
    final points = analytics.recentInterviewScores;
    if (points.length < 2) {
      return const _InsufficientDataMessage(
        message: 'At least two dated, scored interviews are needed.',
      );
    }

    return SizedBox(
      height: 245,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: 10,
          alignment: BarChartAlignment.spaceAround,
          barGroups: [
            for (var index = 0; index < points.length; index++)
              BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: points[index].score,
                    width: 22,
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ],
              ),
          ],
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 2,
            getDrawingHorizontalLine: (value) => FlLine(
              color: AppColors.textSecondary.withValues(alpha: 0.12),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 2,
                reservedSize: 32,
                getTitlesWidget: (value, meta) =>
                    Text(value.toInt().toString(), style: _axisTextStyle),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= points.length) {
                    return const SizedBox.shrink();
                  }
                  final date = points[index].date;
                  return SideTitleWidget(
                    meta: meta,
                    space: 6,
                    child: Text(
                      MaterialLocalizations.of(context).formatShortDate(date),
                      maxLines: 1,
                      style: _axisTextStyle,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _formatScore(double? score) {
    return score == null ? 'N/A' : '${score.toStringAsFixed(1)} / 10';
  }

  static const TextStyle _axisTextStyle = TextStyle(
    color: AppColors.textSecondary,
    fontSize: 10,
  );
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.textSecondary.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _InsufficientDataMessage extends StatelessWidget {
  const _InsufficientDataMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 190,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.show_chart,
                color: AppColors.primary.withValues(alpha: 0.7),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalyticsMessage extends StatelessWidget {
  const _AnalyticsMessage({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 16,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
