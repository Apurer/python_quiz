import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PythonQuizApp());
}

class PythonQuizApp extends StatelessWidget {
  const PythonQuizApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Python Quiz',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),
      home: const QuizPage(),
    );
  }
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctAnswerIndex,
  });

  final int id;
  final String question;
  final List<String> options;
  final int correctAnswerIndex;

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    return QuizQuestion(
      id: (json['id'] as num).toInt(),
      question: json['question'] as String,
      options: (json['options'] as List<dynamic>)
          .map((option) => option.toString())
          .toList(),
      correctAnswerIndex: (json['correctAnswerIndex'] as num).toInt(),
    );
  }
}

class QuizRepository {
  Future<List<QuizQuestion>> loadQuestions() async {
    final rawJson = await rootBundle.loadString('python_questions.json');
    final List<dynamic> parsed = jsonDecode(rawJson) as List<dynamic>;
    return parsed
        .map((item) => QuizQuestion.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}

class QuizPage extends StatefulWidget {
  const QuizPage({super.key});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  final QuizRepository _repository = QuizRepository();
  final Random _random = Random();

  late final Future<List<QuizQuestion>> _questionsFuture;
  List<QuizQuestion> _questionQueue = [];
  QuizQuestion? _currentQuestion;
  int _totalQuestions = 0;
  int _score = 0;
  int? _selectedIndex;
  bool _hasAnswered = false;
  bool _showResults = false;
  bool _initializedQuestions = false;

  @override
  void initState() {
    super.initState();
    _questionsFuture = _repository.loadQuestions();
  }

  void _initializeQueue(List<QuizQuestion> questions) {
    if (_initializedQuestions) return;
    _totalQuestions = questions.length;
    _questionQueue = List<QuizQuestion>.from(questions)..shuffle(_random);
    _currentQuestion = _questionQueue.isNotEmpty ? _questionQueue.first : null;
    _initializedQuestions = true;
  }

  void _selectOption(int index) {
    if (_hasAnswered) return;

    setState(() {
      _selectedIndex = index;
      _hasAnswered = true;
    });
  }

  void _advance() {
    if (!_hasAnswered || _currentQuestion == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick an answer to continue.')),
      );
      return;
    }

    final wasCorrect = _selectedIndex == _currentQuestion!.correctAnswerIndex;
    final answeredQuestion = _currentQuestion!;

    setState(() {
      _questionQueue.removeAt(0);
      if (wasCorrect) {
        _score++;
      } else {
        // Reinsert the missed question at a random position so it comes back later.
        final insertAt = _questionQueue.isEmpty
            ? 0
            : _random.nextInt(_questionQueue.length + 1);
        _questionQueue.insert(insertAt, answeredQuestion);
      }

      _selectedIndex = null;
      _hasAnswered = false;

      if (_questionQueue.isEmpty) {
        _showResults = true;
        _currentQuestion = null;
      } else {
        _currentQuestion = _questionQueue.first;
      }
    });
  }

  void _restartQuiz(List<QuizQuestion> questions) {
    setState(() {
      _score = 0;
      _selectedIndex = null;
      _hasAnswered = false;
      _showResults = false;
      _initializedQuestions = false;
      _initializeQueue(questions);
    });
  }

  Color _optionColor(int optionIndex, QuizQuestion question) {
    if (!_hasAnswered) {
      return Theme.of(context).colorScheme.surface;
    }
    if (optionIndex == question.correctAnswerIndex) {
      return Colors.green.shade50;
    }
    if (optionIndex == _selectedIndex) {
      return Colors.red.shade50;
    }
    return Theme.of(context).colorScheme.surface;
  }

  Widget? _optionIcon(int optionIndex, QuizQuestion question) {
    if (!_hasAnswered) return null;
    if (optionIndex == question.correctAnswerIndex) {
      return Icon(Icons.check_circle, color: Colors.green.shade700);
    }
    if (optionIndex == _selectedIndex) {
      return Icon(Icons.cancel, color: Colors.red.shade700);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Python Quiz'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: FutureBuilder<List<QuizQuestion>>(
        future: _questionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Failed to load questions: ${snapshot.error}'),
            );
          }

          final questions = snapshot.data;
          if (questions == null || questions.isEmpty) {
            return const Center(child: Text('No questions found.'));
          }

          _initializeQueue(questions);

          if (_showResults) {
            return _ResultView(
              score: _score,
              total: _totalQuestions,
              onRestart: () => _restartQuiz(questions),
            );
          }

          final remaining = _questionQueue.length;
          final progress =
              _totalQuestions == 0 ? 0.0 : 1 - (remaining / _totalQuestions);
          final currentNumber = _totalQuestions - remaining + 1;
          final isLastQuestion = remaining == 1;

          if (_currentQuestion == null) {
            return const Center(child: Text('No questions loaded.'));
          }

          return _QuizView(
            question: _currentQuestion!,
            currentNumber: currentNumber,
            totalQuestions: _totalQuestions,
            progress: progress.clamp(0.0, 1.0),
            isLastQuestion: isLastQuestion,
            optionColor: _optionColor,
            optionIcon: _optionIcon,
            onSelect: _selectOption,
            onNext: _advance,
          );
        },
      ),
    );
  }
}

class _QuizView extends StatelessWidget {
  const _QuizView({
    required this.question,
    required this.currentNumber,
    required this.totalQuestions,
    required this.progress,
    required this.isLastQuestion,
    required this.optionColor,
    required this.optionIcon,
    required this.onSelect,
    required this.onNext,
  });

  final QuizQuestion question;
  final int currentNumber;
  final int totalQuestions;
  final double progress;
  final bool isLastQuestion;
  final Color Function(int, QuizQuestion) optionColor;
  final Widget? Function(int, QuizQuestion) optionIcon;
  final ValueChanged<int> onSelect;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Question $currentNumber of $totalQuestions',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: progress),
            ),
            const SizedBox(height: 16),
            Text(
              question.question,
              style:
                  theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.separated(
                itemCount: question.options.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final option = question.options[index];
                  final icon = optionIcon(index, question);
                  return Material(
                    color: optionColor(index, question),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onSelect(index),
                      child: Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _OptionBadge(label: String.fromCharCode(65 + index)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                option,
                                style: theme.textTheme.bodyLarge,
                              ),
                            ),
                            if (icon != null) ...[
                              const SizedBox(width: 12),
                              icon,
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onNext,
                child: Text(
                  isLastQuestion ? 'See Results' : 'Next Question',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionBadge extends StatelessWidget {
  const _OptionBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return CircleAvatar(
      radius: 14,
      backgroundColor: color.withOpacity(0.12),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.score,
    required this.total,
    required this.onRestart,
  });

  final int score;
  final int total;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wrong = (total - score).clamp(0, total);
    final percent = total == 0 ? 0 : ((score / total) * 100).round();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.emoji_events, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('You finished the quiz!', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Correct',
                    value: '$score',
                    color: Colors.green.shade600,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Wrong',
                    value: '$wrong',
                    color: Colors.red.shade600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _StatCard(
              label: 'Accuracy',
              value: '$percent%',
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onRestart,
                child: const Text('Restart'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelMedium?.copyWith(color: color)),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
