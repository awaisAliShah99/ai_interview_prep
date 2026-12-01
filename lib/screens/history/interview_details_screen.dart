import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/interview_history_service.dart';

class InterviewDetailsScreen extends StatefulWidget {
  const InterviewDetailsScreen({super.key, required this.interviewId});

  final String interviewId;

  @override
  State<InterviewDetailsScreen> createState() => _InterviewDetailsScreenState();
}

class _InterviewDetailsScreenState extends State<InterviewDetailsScreen> {
  final InterviewHistoryService _historyService = InterviewHistoryService();
  late Future<DocumentSnapshot<Map<String, dynamic>>> _interviewFuture;

  @override
  void initState() {
    super.initState();
    _loadInterview();
  }

  void _loadInterview() {
    _interviewFuture = _historyService.getInterviewById(widget.interviewId);
  }

  void _retry() {
    setState(_loadInterview);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        title: const Text('Interview Details'),
        backgroundColor: const Color(0xFFF8F7FC),
      ),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _interviewFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _DetailsMessage(
              icon: Icons.error_outline,
              message: 'Unable to load interview details.',
              actionLabel: 'Retry',
              onAction: _retry,
            );
          }

          final document = snapshot.data;
          if (document == null || !document.exists || document.data() == null) {
            return const _DetailsMessage(
              icon: Icons.search_off,
              message: 'This interview could not be found.',
            );
          }

          return _buildDetails(context, document.data()!);
        },
      ),
    );
  }

  Widget _buildDetails(BuildContext context, Map<String, dynamic> data) {
    final responses = data['questions'];
    final questionItems = responses is List ? responses : const <Object?>[];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _displayText(data['targetRole']),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _MetadataRow(
                  label: 'Experience',
                  value: _displayText(data['experience']),
                ),
                _MetadataRow(
                  label: 'Interview date',
                  value: _formatDate(context, data['createdAt']),
                ),
                _MetadataRow(
                  label: 'Overall score',
                  value: _formatScore(data['overallScore']),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Questions and Feedback',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (questionItems.isEmpty)
          const Card(
            color: Colors.white,
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('No question responses are available.'),
            ),
          )
        else
          for (var index = 0; index < questionItems.length; index++)
            _QuestionCard(
              number: index + 1,
              response: _asStringKeyedMap(questionItems[index]),
            ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.number, required this.response});

  final int number;
  final Map<String, Object?>? response;

  @override
  Widget build(BuildContext context) {
    final question = response?['question'];
    final answer = response?['answer'];
    final evaluation = response?['evaluation'];
    final score = response?['score'];

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  foregroundColor: AppColors.primary,
                  child: Text('$number'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _displayText(question),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ResponseSection(title: 'Your Answer', value: _displayText(answer)),
            const SizedBox(height: 12),
            _ResponseSection(
              title: 'AI Evaluation',
              value: _displayText(evaluation),
            ),
            const SizedBox(height: 12),
            _ResponseSection(title: 'Score', value: _formatScore(score)),
          ],
        ),
      ),
    );
  }
}

class _ResponseSection extends StatelessWidget {
  const _ResponseSection({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        SelectableText(value),
      ],
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(label, style: TextStyle(color: Colors.grey.shade700)),
          ),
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

class _DetailsMessage extends StatelessWidget {
  const _DetailsMessage({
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

Map<String, Object?>? _asStringKeyedMap(Object? value) {
  if (value is! Map) {
    return null;
  }

  return <String, Object?>{
    for (final entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };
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
