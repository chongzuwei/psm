import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class QuizPlayScreen extends StatelessWidget {
  const QuizPlayScreen({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final quizzes = FirebaseFirestore.instance
        .collection('quizzes')
        .where('published', isEqualTo: true)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Play Quiz')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: quizzes,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load quizzes.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? const [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('No published quizzes are available yet.'),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                'Choose a quiz',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Pick a topic and test what you know.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              ...docs.asMap().entries.map((entry) {
                final data = entry.value.data();
                final questions =
                    (data['questions'] as List<dynamic>?) ?? const [];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _QuizListCard(
                    title: data['title'] as String? ?? 'Untitled quiz',
                    topic: data['topic'] as String? ?? 'General',
                    questionCount: questions.length,
                    colorIndex: entry.key,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            _QuizAttemptScreen(user: user, quiz: entry.value),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _QuizListCard extends StatelessWidget {
  const _QuizListCard({
    required this.title,
    required this.topic,
    required this.questionCount,
    required this.colorIndex,
    required this.onTap,
  });

  final String title;
  final String topic;
  final int questionCount;
  final int colorIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFFE53935),
      Color(0xFF1976D2),
      Color(0xFFF59E0B),
      Color(0xFF7C3AED),
      Color(0xFF00897B),
    ];
    return Card(
      color: colors[colorIndex % colors.length],
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          child: Row(
            children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        topic.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.help_outline, size: 16, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(
                            '$questionCount question${questionCount == 1 ? '' : 's'}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Colors.white24,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuizAttemptScreen extends StatefulWidget {
  const _QuizAttemptScreen({required this.user, required this.quiz});

  final User user;
  final QueryDocumentSnapshot<Map<String, dynamic>> quiz;

  @override
  State<_QuizAttemptScreen> createState() => _QuizAttemptScreenState();
}

class _QuizAttemptScreenState extends State<_QuizAttemptScreen> {
  late final List<Map<String, dynamic>> _questions;
  late final List<int?> _answers;
  int _currentQuestion = 0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final stored =
        (widget.quiz.data()['questions'] as List<dynamic>?) ?? const [];
    _questions = stored
        .map((question) => Map<String, dynamic>.from(question as Map))
        .toList();
    _answers = List<int?>.filled(_questions.length, null);
  }

  void _goToNextQuestion() {
    if (_answers[_currentQuestion] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose an answer to continue.')),
      );
      return;
    }
    if (_currentQuestion < _questions.length - 1) {
      setState(() => _currentQuestion++);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    if (_answers.any((answer) => answer == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Answer every question before submitting.'),
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    final correct = List.generate(_questions.length, (index) {
      final expected =
          (_questions[index]['correctAnswer'] as num?)?.toInt() ?? 0;
      return _answers[index] == expected;
    }).where((value) => value).length;
    final score = _questions.isEmpty
        ? 0
        : ((correct / _questions.length) * 100).round();
    try {
      await FirebaseFirestore.instance.collection('attempts').add({
        'quizId': widget.quiz.id,
        'quizTitle': widget.quiz.data()['title'] as String? ?? 'Quiz',
        'teacherId': widget.quiz.data()['ownerId'],
        'studentId': widget.user.uid,
        'score': score,
        'correctAnswers': correct,
        'totalQuestions': _questions.length,
        'submittedAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Quiz complete'),
          content: Text(
            'You scored $score% ($correct/${_questions.length} correct).',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save attempt (${error.code}).')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.quiz.data();
    return Scaffold(
      appBar: AppBar(
        title: Text(data['title'] as String? ?? 'Quiz'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_currentQuestion + 1}/${_questions.length}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: _questions.isEmpty
          ? const Center(child: Text('This quiz has no questions.'))
          : Column(
              children: [
                LinearProgressIndicator(
                  value: (_currentQuestion + 1) / _questions.length,
                  minHeight: 6,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
                    children: [
                      if ((data['description'] as String?)?.trim().isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            data['description'] as String,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      _KahootQuestionCard(
                        number: _currentQuestion + 1,
                        total: _questions.length,
                        question: _questions[_currentQuestion],
                        selected: _answers[_currentQuestion],
                        onSelected: (value) => setState(
                          () => _answers[_currentQuestion] = value,
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      if (_currentQuestion > 0)
                        OutlinedButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => setState(() => _currentQuestion--),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Back'),
                        ),
                      if (_currentQuestion > 0) const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _submitting ? null : _goToNextQuestion,
                          icon: Icon(
                            _currentQuestion == _questions.length - 1
                                ? Icons.check_circle_outline
                                : Icons.arrow_forward,
                          ),
                          label: Text(
                            _submitting
                                ? 'Submitting...'
                                : _currentQuestion == _questions.length - 1
                                    ? 'Finish quiz'
                                    : 'Next question',
                          ),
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

class _KahootQuestionCard extends StatelessWidget {
  const _KahootQuestionCard({
    required this.number,
    required this.total,
    required this.question,
    required this.selected,
    required this.onSelected,
  });

  final int number;
  final int total;
  final Map<String, dynamic> question;
  final int? selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final options =
        (question['options'] as List<dynamic>?)?.cast<String>() ??
        const <String>[];
    const colors = [
      Color(0xFFE53935),
      Color(0xFF1976D2),
      Color(0xFFF59E0B),
      Color(0xFF2E7D32),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Question $number of $total',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              question['prompt'] as String? ?? 'Question',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 600 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: options.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 72,
              ),
              itemBuilder: (context, index) {
                final isSelected = index == selected;
                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: 'Answer ${String.fromCharCode(65 + index)}: ${options[index]}',
                  child: InkWell(
                    onTap: () => onSelected(index),
                    borderRadius: BorderRadius.circular(14),
                    child: Ink(
                      decoration: BoxDecoration(
                        color: colors[index % colors.length],
                        borderRadius: BorderRadius.circular(14),
                        border: isSelected
                            ? Border.all(color: Colors.white, width: 4)
                            : null,
                        boxShadow: isSelected
                            ? const [BoxShadow(color: Color(0x44000000), blurRadius: 8)]
                            : null,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Text(
                              String.fromCharCode(65 + index),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                options[index],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(Icons.check_circle, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
