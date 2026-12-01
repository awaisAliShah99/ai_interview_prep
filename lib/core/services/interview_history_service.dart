import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class InterviewHistoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<String> saveInterview({
    required String targetRole,
    required String experience,
    required List<String> questions,
    required List<String> answers,
    required List<String> evaluations,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw const InterviewHistoryException('User is not logged in.');
    }

    if (targetRole.trim().isEmpty || experience.trim().isEmpty) {
      throw ArgumentError('Target role and experience are required.');
    }

    if (questions.isEmpty ||
        questions.length != answers.length ||
        questions.length != evaluations.length ||
        questions.any((value) => value.trim().isEmpty) ||
        answers.any((value) => value.trim().isEmpty) ||
        evaluations.any((value) => value.trim().isEmpty)) {
      throw ArgumentError(
        'Questions, answers, and evaluations must be complete and aligned.',
      );
    }

    final responses = List.generate(questions.length, (index) {
      return <String, Object?>{
        'question': questions[index].trim(),
        'answer': answers[index].trim(),
        'evaluation': evaluations[index].trim(),
        'score': _extractScore(evaluations[index]),
      };
    });

    final validScores = responses
        .map((response) => response['score'])
        .whereType<double>()
        .toList();
    final overallScore = validScores.isEmpty
        ? null
        : validScores.reduce((total, score) => total + score) /
              validScores.length;

    try {
      final document = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('interviews')
          .add({
            'targetRole': targetRole.trim(),
            'experience': experience.trim(),
            'questions': responses,
            'overallScore': overallScore,
            'totalQuestions': questions.length,
            'evaluatedQuestions': evaluations.length,
            'createdAt': FieldValue.serverTimestamp(),
          });

      return document.id;
    } on FirebaseException {
      throw const InterviewHistoryException(
        'Unable to save interview history. Please try again.',
      );
    }
  }

  Future<QuerySnapshot<Map<String, dynamic>>> getInterviewHistory() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw const InterviewHistoryException('User is not logged in.');
    }

    try {
      return await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('interviews')
          .orderBy('createdAt', descending: true)
          .get();
    } on FirebaseException {
      throw const InterviewHistoryException(
        'Unable to retrieve interview history. Please try again.',
      );
    }
  }

  Future<QuerySnapshot<Map<String, dynamic>>>
  getInterviewHistoryForAnalytics() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw const InterviewHistoryException('User is not logged in.');
    }

    try {
      return await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('interviews')
          .get();
    } on FirebaseException {
      throw const InterviewHistoryException(
        'Unable to retrieve interview analytics. Please try again.',
      );
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getInterviewById(
    String interviewId,
  ) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw const InterviewHistoryException('User is not logged in.');
    }
    if (interviewId.trim().isEmpty || interviewId.contains('/')) {
      throw ArgumentError.value(interviewId, 'interviewId');
    }

    try {
      return await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('interviews')
          .doc(interviewId)
          .get();
    } on FirebaseException {
      throw const InterviewHistoryException(
        'Unable to retrieve the interview. Please try again.',
      );
    }
  }

  double? _extractScore(String evaluation) {
    final match = RegExp(
      r'\bscore\s*:?\s*([+-]?\d+(?:\.\d+)?)\b',
      caseSensitive: false,
    ).firstMatch(evaluation);
    final score = double.tryParse(match?.group(1) ?? '');

    if (score == null || !score.isFinite || score < 0 || score > 10) {
      return null;
    }

    return score;
  }
}

class InterviewHistoryException implements Exception {
  const InterviewHistoryException(this.message);

  final String message;

  @override
  String toString() => message;
}
