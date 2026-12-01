import 'package:ai_interview_prep/core/models/interview_analytics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InterviewAnalytics.fromDocuments', () {
    test('returns empty totals and no scores for empty history', () {
      final analytics = InterviewAnalytics.fromDocuments([]);

      expect(analytics.totalSavedInterviews, 0);
      expect(analytics.averageOverallScore, isNull);
      expect(analytics.bestInterviewScore, isNull);
      expect(analytics.totalEvaluatedQuestions, 0);
      expect(analytics.scoreProgress, isEmpty);
      expect(analytics.recentInterviewScores, isEmpty);
    });

    test('averages only finite scores in the 0 to 10 range', () {
      final analytics = InterviewAnalytics.fromDocuments([
        {'overallScore': 4},
        {'overallScore': 8.0},
        {'overallScore': null},
        {'overallScore': -1},
        {'overallScore': 11},
        {'overallScore': double.nan},
        {'overallScore': double.infinity},
        {'overallScore': '7'},
      ]);

      expect(analytics.totalSavedInterviews, 8);
      expect(analytics.averageOverallScore, 6);
      expect(analytics.bestInterviewScore, 8);
    });

    test('keeps undated scores in aggregates but omits them from charts', () {
      final analytics = InterviewAnalytics.fromDocuments([
        {'overallScore': 9},
        {'overallScore': 6, 'createdAt': DateTime.utc(2025, 2, 1)},
        {'overallScore': 8, 'createdAt': DateTime.utc(2025, 1, 1)},
        {'overallScore': null, 'createdAt': DateTime.utc(2025, 3, 1)},
      ]);

      expect(analytics.averageOverallScore, 23 / 3);
      expect(analytics.scoreProgress, hasLength(2));
      expect(
        analytics.scoreProgress.map((point) => point.date),
        orderedEquals([DateTime.utc(2025, 1, 1), DateTime.utc(2025, 2, 1)]),
      );
      expect(analytics.scoreProgress.map((point) => point.score), [8, 6]);
    });

    test(
      'uses stored evaluated counts and falls back for malformed values',
      () {
        final analytics = InterviewAnalytics.fromDocuments([
          {
            'evaluatedQuestions': 3,
            'questions': [
              {'evaluation': 'Ignored because stored count is valid'},
            ],
          },
          {
            'evaluatedQuestions': -1,
            'questions': [
              {'evaluation': '  Good feedback  '},
              {'evaluation': '   '},
              {'evaluation': null},
              'not a response map',
            ],
          },
          {
            'evaluatedQuestions': 2.5,
            'questions': [
              {'evaluation': 'Valid'},
              {'evaluation': 'Also valid'},
            ],
          },
        ]);

        expect(analytics.totalEvaluatedQuestions, 6);
      },
    );

    test('compares at most the five most recent dated scored interviews', () {
      final analytics = InterviewAnalytics.fromDocuments([
        for (var month = 1; month <= 7; month++)
          {
            'overallScore': month.toDouble(),
            'createdAt': DateTime.utc(2025, month, 1),
          },
        {'overallScore': 10, 'createdAt': null},
      ]);

      expect(analytics.recentInterviewScores, hasLength(5));
      expect(
        analytics.recentInterviewScores.first.date,
        DateTime.utc(2025, 3, 1),
      );
      expect(
        analytics.recentInterviewScores.last.date,
        DateTime.utc(2025, 7, 1),
      );
    });
  });
}
