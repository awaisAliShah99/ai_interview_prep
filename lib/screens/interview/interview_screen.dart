import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/ai_interview_service.dart';
import '../../core/services/audio_recording_service.dart';
import '../../core/services/audio_playback_service.dart';
import '../../core/services/speech_to_text_service.dart';
import '../../core/services/interview_history_service.dart';

class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key});

  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> {
  final _roleController = TextEditingController();
  final _experienceController = TextEditingController();

  final AiInterviewService _aiService = AiInterviewService();
  final AudioRecordingService _recordingService = AudioRecordingService();
  final AudioPlaybackService _playbackService = AudioPlaybackService();
  final SpeechToTextService _speechService = SpeechToTextService();
  final InterviewHistoryService _interviewHistoryService =
      InterviewHistoryService();

  final Map<int, TextEditingController> _answerControllers = {};
  final Map<int, String> _evaluations = {};

  bool _isEvaluating = false;
  bool _isSaving = false;
  bool _isSaved = false;

  bool _isListening = false;
  bool _speechAvailable = false;
  int? _listeningQuestionIndex;

  List<String> _questions = [];
  final Map<int, String> _recordings = {};

  bool _isGenerating = false;
  bool _isRecording = false;
  int? _recordingQuestionIndex;

  bool get _canSaveInterview {
    if (_questions.isEmpty ||
        _roleController.text.trim().isEmpty ||
        _experienceController.text.trim().isEmpty) {
      return false;
    }

    for (var index = 0; index < _questions.length; index++) {
      if ((_answerControllers[index]?.text.trim().isNotEmpty ?? false) ==
              false ||
          (_evaluations[index]?.trim().isNotEmpty ?? false) == false) {
        return false;
      }
    }

    return true;
  }

  @override
  void initState() {
    super.initState();
    _initializeSpeech();
  }

  Future<void> _initializeSpeech() async {
    final available = await _speechService.initialize();

    if (!mounted) return;

    setState(() {
      _speechAvailable = available;
    });
  }

  Future<void> _startListening(int index) async {
    if (!_speechAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Speech recognition is not available')),
      );
      return;
    }

    if (_isRecording) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stop audio recording first')),
      );
      return;
    }

    setState(() {
      _isListening = true;
      _listeningQuestionIndex = index;
      _answerControllers[index]!.clear();
      _evaluations.remove(index);
      _isSaved = false;
    });

    await _speechService.startListening(
      onText: (text) {
        if (!mounted) return;

        setState(() {
          _answerControllers[index]!.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          );
          _evaluations.remove(index);
          _isSaved = false;
        });
      },
    );
  }

  void _onAnswerChanged(int index) {
    setState(() {
      _evaluations.remove(index);
      _isSaved = false;
    });
  }

  Future<void> _stopListening() async {
    await _speechService.stopListening();

    if (!mounted) return;

    setState(() {
      _isListening = false;
      _listeningQuestionIndex = null;
    });
  }

  Future<void> _evaluateAnswer(int index) async {
    final answer = _answerControllers[index]?.text.trim() ?? '';

    if (answer.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter or speak your answer first'),
        ),
      );
      return;
    }

    setState(() {
      _isEvaluating = true;
    });

    try {
      final evaluation = await _aiService.evaluateAnswer(
        question: _questions[index],
        answer: answer,
        targetRole: _roleController.text.trim(),
        experience: _experienceController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _evaluations[index] = evaluation;
        _isSaved = false;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Evaluation error: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isEvaluating = false;
        });
      }
    }
  }

  Future<void> _generateQuestions() async {
    if (_roleController.text.trim().isEmpty ||
        _experienceController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your role and experience')),
      );
      return;
    }

    for (final controller in _answerControllers.values) {
      controller.dispose();
    }
    _answerControllers.clear();

    setState(() {
      _isGenerating = true;
      _questions = [];
      _recordings.clear();
      _evaluations.clear();
      _isSaved = false;
    });

    try {
      final questions = await _aiService.generateQuestions(
        targetRole: _roleController.text.trim(),
        experience: _experienceController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _questions = questions;
        for (var index = 0; index < questions.length; index++) {
          _answerControllers[index] = TextEditingController();
        }
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error generating questions: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
      }
    }
  }

  Future<void> _saveInterview() async {
    if (_isSaving ||
        _isSaved ||
        !_canSaveInterview ||
        _isGenerating ||
        _isRecording ||
        _isListening ||
        _isEvaluating) {
      return;
    }

    final questions = List<String>.of(_questions);
    final answers = List.generate(
      questions.length,
      (index) => _answerControllers[index]!.text.trim(),
    );
    final evaluations = List.generate(
      questions.length,
      (index) => _evaluations[index]!.trim(),
    );

    setState(() {
      _isSaving = true;
    });

    try {
      await _interviewHistoryService.saveInterview(
        targetRole: _roleController.text.trim(),
        experience: _experienceController.text.trim(),
        questions: questions,
        answers: answers,
        evaluations: evaluations,
      );

      if (!mounted) return;

      setState(() {
        _isSaved = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Interview saved successfully.')),
      );
    } on Exception {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to save interview. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _startRecording(int index) async {
    try {
      await _playbackService.stopPlayback();

      final started = await _recordingService.startRecording();

      if (!mounted) return;

      if (!started) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission is required')),
        );
        return;
      }

      setState(() {
        _isRecording = true;
        _recordingQuestionIndex = index;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Recording error: $e')));
    }
  }

  Future<void> _stopRecording() async {
    try {
      final filePath = await _recordingService.stopRecording();

      if (!mounted) return;

      setState(() {
        if (filePath != null && _recordingQuestionIndex != null) {
          _recordings[_recordingQuestionIndex!] = filePath;
        }

        _isRecording = false;
        _recordingQuestionIndex = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recording saved successfully!')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error stopping recording: $e')));
    }
  }

  Future<void> _playRecording(String filePath) async {
    try {
      await _playbackService.playRecording(filePath);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Playback error: $e')));
    }
  }

  Future<void> _stopPlayback() async {
    await _playbackService.stopPlayback();
  }

  @override
  void dispose() {
    _roleController.dispose();
    _experienceController.dispose();
    for (final controller in _answerControllers.values) {
      controller.dispose();
    }

    unawaited(_recordingService.dispose());
    unawaited(_playbackService.dispose());
    unawaited(_speechService.stopListening());

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        title: const Text('AI Mock Interview'),
        backgroundColor: const Color(0xFFF8F7FC),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Prepare for Your Interview',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your details to generate personalized '
              'interview questions using AI.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),

            TextField(
              controller: _roleController,
              enabled: !_isSaving,
              onChanged: (_) {
                setState(() {
                  _isSaved = false;
                });
              },
              decoration: const InputDecoration(
                labelText: 'Target Role',
                hintText: 'e.g. Flutter Developer',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            TextField(
              controller: _experienceController,
              enabled: !_isSaving,
              onChanged: (_) {
                setState(() {
                  _isSaved = false;
                });
              },
              decoration: const InputDecoration(
                labelText: 'Experience',
                hintText: 'e.g. 1 year, Fresh Graduate',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed:
                    _isGenerating || _isRecording || _isListening || _isSaving
                    ? null
                    : _generateQuestions,
                icon: const Icon(Icons.auto_awesome),
                label: Text(
                  _isGenerating
                      ? 'Generating Questions...'
                      : 'Generate Questions',
                ),
              ),
            ),

            const SizedBox(height: 24),

            if (_questions.isNotEmpty) ...[
              const Text(
                'Your Interview Questions',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              for (int i = 0; i < _questions.length; i++)
                Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(child: Text('${i + 1}')),
                          title: Text(_questions[i]),
                        ),

                        const Divider(),
                        if (_isListening && _listeningQuestionIndex == i) ...[
                          const Text(
                            'Listening... Speak your answer',
                            style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _stopListening,
                              icon: const Icon(Icons.stop),
                              label: const Text('Stop Speaking'),
                            ),
                          ),
                        ] else ...[
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed:
                                  _isRecording || _isListening || _isSaving
                                  ? null
                                  : () => _startListening(i),
                              icon: const Icon(Icons.mic),
                              label: const Text('Speak Answer (Live Text)'),
                            ),
                          ),
                        ],

                        const SizedBox(height: 10),
                        TextField(
                          controller: _answerControllers[i],
                          enabled:
                              !_isSaving &&
                              !_isEvaluating &&
                              !(_isListening && _listeningQuestionIndex == i),
                          onChanged: (_) => _onAnswerChanged(i),
                          keyboardType: TextInputType.multiline,
                          minLines: 3,
                          maxLines: 6,
                          decoration: const InputDecoration(
                            labelText: 'Your Answer',
                            hintText: 'Type your answer in Urdu, Roman Urdu, or English',
                            alignLabelWithHint: true,
                            border: OutlineInputBorder(),
                          ),
                        ),

                        if (_answerControllers[i]!.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed:
                                  _isEvaluating || _isListening || _isSaving
                                  ? null
                                  : () => _evaluateAnswer(i),
                              icon: const Icon(Icons.psychology),
                              label: Text(
                                _isEvaluating
                                    ? 'AI Evaluating Answer...'
                                    : 'Evaluate Answer with AI',
                              ),
                            ),
                          ),
                        ],

                        if (_evaluations.containsKey(i)) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'AI Evaluation',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: SelectableText(_evaluations[i]!),
                          ),
                        ],

                        if (_isRecording && _recordingQuestionIndex == i) ...[
                          const Text(
                            'Recording in progress...',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _stopRecording,
                              icon: const Icon(Icons.stop),
                              label: const Text('Stop Recording'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ] else ...[
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed:
                                  _isRecording || _isListening || _isSaving
                                  ? null
                                  : () => _startRecording(i),
                              icon: const Icon(Icons.mic),
                              label: const Text('Record Answer'),
                            ),
                          ),

                          if (_recordings.containsKey(i)) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Answer recorded successfully',
                              style: TextStyle(color: Colors.green),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        _playRecording(_recordings[i]!),
                                    icon: const Icon(Icons.play_arrow),
                                    label: const Text('Play'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _stopPlayback,
                                    icon: const Icon(Icons.stop),
                                    label: const Text('Stop Audio'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      _canSaveInterview &&
                          !_isSaved &&
                          !_isSaving &&
                          !_isGenerating &&
                          !_isRecording &&
                          !_isListening &&
                          !_isEvaluating
                      ? _saveInterview
                      : null,
                  icon: const Icon(Icons.save),
                  label: Text(
                    _isSaving
                        ? 'Saving Interview...'
                        : _isSaved
                        ? 'Interview Saved'
                        : 'Save Interview',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
