import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class FeedbackSubmissionScreen extends StatefulWidget {
  const FeedbackSubmissionScreen({
    super.key,
    required this.user,
    required this.role,
  });

  final User user;
  final String role;

  @override
  State<FeedbackSubmissionScreen> createState() =>
      _FeedbackSubmissionScreenState();
}

class _FeedbackMoodPicker extends StatelessWidget {
  const _FeedbackMoodPicker({required this.rating, required this.onChanged});

  final int rating;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const moods = [
      (Icons.sentiment_very_dissatisfied, 'Very difficult', Color(0xFFF97316)),
      (Icons.sentiment_dissatisfied, 'Needs improvement', Color(0xFF93C5FD)),
      (Icons.sentiment_neutral, 'Okay', Color(0xFFBFDBFE)),
      (Icons.sentiment_satisfied, 'Good', Color(0xFF93C5FD)),
      (Icons.sentiment_very_satisfied, 'Excellent', Color(0xFF60A5FA)),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: moods.asMap().entries.map((entry) {
        final value = entry.key + 1;
        final selected = value == rating;
        final mood = entry.value;
        return Semantics(
          button: true,
          selected: selected,
          label: mood.$2,
          child: InkWell(
            onTap: () => onChanged(value),
            borderRadius: BorderRadius.circular(32),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? const Color(0xFFFF7A18) : mood.$3,
                border: Border.all(
                  color: selected ? const Color(0xFFE85D04) : Colors.white,
                  width: selected ? 3 : 2,
                ),
              ),
              child: Icon(
                mood.$1,
                color: selected ? Colors.white : const Color(0xFF1E3A5F),
                size: 27,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _FeedbackSubmissionScreenState extends State<FeedbackSubmissionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _commentController = TextEditingController();
  String? _teacherId;
  String? _selectedTopic;
  int _rating = 0;
  bool _saving = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_teacherId == null || _rating == 0) {
      _showMessage('Choose a teacher and rating first.');
      return;
    }

    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('feedback').add({
        'teacherId': _teacherId,
        'authorId': widget.user.uid,
        'authorEmail': widget.user.email,
        'authorRole': widget.role.trim().toLowerCase(),
        'rating': _rating,
        'text': _commentController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      _commentController.clear();
      setState(() {
        _rating = 0;
        _selectedTopic = null;
      });
      _showMessage('Feedback submitted to the teacher.');
    } on FirebaseException catch (error) {
      if (mounted) _showMessage('Could not submit feedback (${error.code}).');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final teachers = FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'teacher')
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Feedback')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: teachers,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load teachers.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final teacherDocs = snapshot.data?.docs ?? const [];
          if (teacherDocs.isEmpty) {
            return const Center(child: Text('No teachers are available yet.'));
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Tell us what can be improved?',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text('Your feedback helps teachers make lessons better.'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _teacherId,
                  decoration: const InputDecoration(
                    labelText: 'Teacher to review',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  items: teacherDocs.map((document) {
                    final data = document.data();
                    final name = (data['displayName'] as String?)?.trim();
                    final email = data['email'] as String? ?? 'Teacher';
                    return DropdownMenuItem(
                      value: document.id,
                      child: Text(name?.isNotEmpty == true ? name! : email),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _teacherId = value),
                  validator: (value) =>
                      value == null ? 'Select a teacher' : null,
                ),
                const SizedBox(height: 24),
                Text(
                  'How was your experience?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _FeedbackMoodPicker(
                  rating: _rating,
                  onChanged: (value) => setState(() => _rating = value),
                ),
                if (_rating == 0)
                  const Text(
                    'Choose one to continue.',
                    style: TextStyle(color: Colors.red),
                  ),
                const SizedBox(height: 20),
                Text(
                  'What should we know?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    'Lesson pace',
                    'Clear explanations',
                    'Activities',
                    'Learning materials',
                    'Other',
                  ].map((topic) => ChoiceChip(
                    label: Text(topic),
                    selected: _selectedTopic == topic,
                    onSelected: (_) => setState(() => _selectedTopic = topic),
                  )).toList(),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _commentController,
                  minLines: 4,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    hintText: 'Other suggestions...',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) => value?.trim().isEmpty == true
                      ? 'Write some feedback'
                      : null,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Submitting...' : 'Submit'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
