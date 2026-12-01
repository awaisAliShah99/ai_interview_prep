import 'package:cloud_firestore/cloud_firestore.dart';

class InterviewAnalytics {
  const InterviewAnalytics({
    required this.totalSavedInterviews,
    required this.averageOverallScore,
    required this.bestInterviewScore,
    required this.totalEvaluatedQuestions,
    required this.scoreProgress,
    required this.recentInterviewScores,
  });

  factory InterviewAnalytics.fromDocuments(
    Iterable<Map<String, dynamic>> documents,
  ) {
    final allScores = <double>[];
    final datedScores = <_IndexedScore>[];
    var totalEvaluatedQuestions = 0;
    var index = 0;
    var totalSavedInterviews = 0;

    for (final document in documents) {
      totalSavedInterviews++;
      totalEvaluatedQuestions +=
          _validQuestionCount(document['evaluatedQuestions']) ??
          _countEvaluations(document['questions']);

      final score = _validScore(document['overallScore']);
      final date = _dateFrom(document['createdAt']);
      if (score != null) {
        allScores.add(score);
        if (date != null) {
          datedScores.add(
            _IndexedScore(index, InterviewScorePoint(date, score)),
          );
        }
      }
      index++;
    }

    datedScores.sort((left, right) {
      final dateComparison = left.point.date.compareTo(right.point.date);
      return dateComparison != 0
          ? dateComparison
          : left.index.compareTo(right.index);
    });

    final progress = datedScores.map((item) => item.point).toList();
    final recent = progress.length <= 5
        ? progress
        : progress.skip(progress.length - 5).toList();
    final average = allScores.isEmpty
        ? null
        : allScores.reduce((total, score) => total + score) / allScores.length;

    return InterviewAnalytics(
      totalSavedInterviews: totalSavedInterviews,
      averageOverallScore: average,
      bestInterviewScore: allScores.isEmpty
          ? null
          : allScores.reduce((best, score) => score > best ? score : best),
      totalEvaluatedQuestions: totalEvaluatedQuestions,
      scoreProgress: List.unmodifiable(progress),
      recentInterviewScores: List.unmodifiable(recent),
    );
  }

  final int totalSavedInterviews;
  final double? averageOverallScore;
  final double? bestInterviewScore;
  final int totalEvaluatedQuestions;
  final List<InterviewScorePoint> scoreProgress;
  final List<InterviewScorePoint> recentInterviewScores;

  static double? _validScore(Object? value) {
    if (value is! num || !value.isFinite) {
      return null;
    }

    final score = value.toDouble();
    return score >= 0 && score <= 10 ? score : null;
  }

  static int? _validQuestionCount(Object? value) {
    if (value is! num || !value.isFinite || value < 0 || value % 1 != 0) {
      return null;
    }
    return value.toInt();
  }

  static int _countEvaluations(Object? value) {
    if (value is! List) {
      return 0;
    }

    return value.where((question) {
      if (question is! Map) {
        return false;
      }
      final evaluation = question['evaluation'];
      return evaluation is String && evaluation.trim().isNotEmpty;
    }).length;
  }

  static DateTime? _dateFrom(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }
}

class InterviewScorePoint {
  const InterviewScorePoint(this.date, this.score);

  final DateTime date;
  final double score;
}

class _IndexedScore {
  const _IndexedScore(this.index, this.point);

  final int index;
  final InterviewScorePoint point;
}
