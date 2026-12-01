import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/interview_history_service.dart';
import 'interview_details_screen.dart';

class InterviewHistoryScreen extends StatefulWidget {
  const InterviewHistoryScreen({super.key});

  @override
  State<InterviewHistoryScreen> createState() => _InterviewHistoryScreenState();
}

class _InterviewHistoryScreenState extends State<InterviewHistoryScreen> {
  final InterviewHistoryService _historyService = InterviewHistoryService();
  late Future<QuerySnapshot<Map<String, dynamic>>> _historyFuture;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _loadHistory() {
    _historyFuture = _historyService.getInterviewHistory();
  }

  void _retry() {
    setState(_loadHistory);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        title: const Text('Interview History'),
        backgroundColor: const Color(0xFFF8F7FC),
      ),
      body: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _HistoryMessage(
              icon: Icons.error_outline,
              message: 'Unable to load interview history.',
              actionLabel: 'Retry',
              onAction: _retry,
            );
          }

          final interviews = snapshot.data?.docs ?? [];
          if (interviews.isEmpty) {
            return const _HistoryMessage(
              icon: Icons.history,
              message: 'No saved interviews yet.',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: interviews.length,
            itemBuilder: (context, index) {
              final interview = interviews[index];
              final data = interview.data();

              return Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            InterviewDetailsScreen(interviewId: interview.id),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _displayText(data['targetRole']),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios, size: 16),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _InterviewMetadata(
                          icon: Icons.work_outline,
                          label: 'Experience',
                          value: _displayText(data['experience']),
                        ),
                        _InterviewMetadata(
                          icon: Icons.calendar_today_outlined,
                          label: 'Interview date',
                          value: _formatDate(context, data['createdAt']),
                        ),
                        _InterviewMetadata(
                          icon: Icons.star_outline,
                          label: 'Overall score',
                          value: _formatScore(data['overallScore']),
                        ),
                        _InterviewMetadata(
                          icon: Icons.quiz_outlined,
                          label: 'Total questions',
                          value: _formatQuestionCount(
                            data['totalQuestions'],
                            data['questions'],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _InterviewMetadata extends StatelessWidget {
  const _InterviewMetadata({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Text('$label: ', style: TextStyle(color: Colors.grey.shade700)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({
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
            Icon(icon, size: 48, color: Colors.grey.shade500),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 16),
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

String _displayText(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return 'N/A';
}

String _formatScore(Object? value) {
  if (value is num && value.isFinite) {
    return '${value.toStringAsFixed(1)} / 10';
  }
  return 'N/A';
}

String _formatDate(BuildContext context, Object? value) {
  final DateTime? date;
  if (value is Timestamp) {
    date = value.toDate();
  } else if (value is DateTime) {
    date = value;
  } else {
    date = null;
  }
  return date == null
      ? 'N/A'
      : MaterialLocalizations.of(context).formatMediumDate(date);
}

String _formatQuestionCount(Object? totalQuestions, Object? questions) {
  if (totalQuestions is num && totalQuestions.isFinite && totalQuestions >= 0) {
    return totalQuestions.toInt().toString();
  }
  if (questions is List) {
    return questions.length.toString();
  }
  return 'N/A';
}
