import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProgressTrackingScreen extends StatefulWidget {
  const ProgressTrackingScreen({
    super.key,
    required this.user,
    required this.role,
  });

  final User user;
  final String role;

  @override
  State<ProgressTrackingScreen> createState() => _ProgressTrackingScreenState();
}

class _ProgressTrackingScreenState extends State<ProgressTrackingScreen> {
  String? _studentId;

  @override
  Widget build(BuildContext context) {
    final students = FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'student')
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: students,
        builder: (context, studentsSnapshot) {
          if (studentsSnapshot.hasError) {
            return const Center(
              child: Text('Unable to load student profiles.'),
            );
          }
          if (studentsSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final studentDocs = studentsSnapshot.data?.docs ?? const [];
          if (studentDocs.isEmpty) {
            return const Center(
              child: Text('No student records are available yet.'),
            );
          }
          final selectedId =
              studentDocs.any((student) => student.id == _studentId)
              ? _studentId
              : studentDocs.first.id;
          if (_studentId != selectedId) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _studentId == null) {
                setState(() => _studentId = selectedId);
              }
            });
          }
          final selectedStudent = studentDocs.firstWhere(
            (student) => student.id == selectedId,
          );
          final studentData = selectedStudent.data();
          final attempts = widget.role == 'teacher'
              ? FirebaseFirestore.instance
                    .collection('attempts')
                    .where('teacherId', isEqualTo: widget.user.uid)
                    .snapshots()
              : FirebaseFirestore.instance
                    .collection('attempts')
                    .where('studentId', isEqualTo: selectedId)
                    .snapshots();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Text(
                widget.role == 'teacher'
                    ? 'Student progress'
                    : 'Your child\'s progress',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'See learning activity and quiz performance at a glance.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedId,
                decoration: InputDecoration(
                  labelText: widget.role == 'teacher' ? 'Choose student' : 'Choose child',
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                items: studentDocs.map((student) {
                  final data = student.data();
                  final name = (data['displayName'] as String?)?.trim();
                  final email = data['email'] as String? ?? 'Student';
                  return DropdownMenuItem(
                    value: student.id,
                    child: Text(name?.isNotEmpty == true ? name! : email),
                  );
                }).toList(),
                onChanged: (value) => setState(() => _studentId = value),
              ),
              const SizedBox(height: 16),
              _ProgressStudentHeader(
                name: studentData['displayName'] as String? ??
                    studentData['email'] as String? ??
                    'Child',
              ),
              const SizedBox(height: 12),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: attempts,
                builder: (context, attemptsSnapshot) {
                  if (attemptsSnapshot.hasError) {
                    return const Text('Unable to load performance records.');
                  }
                  if (attemptsSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final records =
                      ([...?attemptsSnapshot.data?.docs]
                            .where(
                              (record) =>
                                  widget.role != 'teacher' ||
                                  record.data()['studentId'] == selectedId,
                            )
                            .toList())
                        ..sort((a, b) => _date(b).compareTo(_date(a)));
                  final scores = records
                      .map((record) => _number(record.data()['score']))
                      .whereType<double>()
                      .toList();
                  final average = scores.isEmpty
                      ? null
                      : scores.reduce((a, b) => a + b) / scores.length;
                  final latest = scores.isEmpty ? null : scores.first;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _ProgressMetric(
                              label: 'Quizzes completed',
                              value: '${records.length}',
                              icon: Icons.assignment_turned_in_outlined,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ProgressMetric(
                              label: 'Average score',
                              value: average == null
                                  ? '--'
                                  : '${average.toStringAsFixed(0)}%',
                              icon: Icons.insights_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _ProgressMetric(
                        label: 'Latest result',
                        value: latest == null
                            ? '--'
                            : '${latest.toStringAsFixed(0)}%',
                        icon: Icons.trending_up_outlined,
                      ),
                      const SizedBox(height: 16),
                      _ActivityChart(scores: scores),
                      const SizedBox(height: 20),
                      Text(
                        'Performance history',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      if (records.isEmpty)
                        const Text('No completed quizzes for this child yet.')
                      else
                        ...records.map((record) {
                          final data = record.data();
                          final score = _number(data['score']);
                          return Card(
                            elevation: 0,
                            child: ListTile(
                              leading: const Icon(Icons.quiz_outlined),
                              title: Text(
                                data['quizTitle'] as String? ?? 'Quiz',
                              ),
                              subtitle: Text(_dateLabel(_date(record))),
                              trailing: Text(
                                score == null
                                    ? '--'
                                    : '${score.toStringAsFixed(0)}%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          );
                        }),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  static double? _number(Object? value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
  static DateTime _date(QueryDocumentSnapshot<Map<String, dynamic>> record) =>
      record.data()['submittedAt'] is Timestamp
      ? (record.data()['submittedAt'] as Timestamp).toDate()
      : DateTime.fromMillisecondsSinceEpoch(0);
  static String _dateLabel(DateTime date) => date.millisecondsSinceEpoch == 0
      ? 'Date unavailable'
      : '${date.day}/${date.month}/${date.year}';
}

class _ProgressStudentHeader extends StatelessWidget {
  const _ProgressStudentHeader({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF2563EB)],
        ),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 24,
            backgroundColor: Color(0xFFE0E7FF),
            foregroundColor: Color(0xFF3730A3),
            child: Icon(Icons.school_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Learning overview', style: TextStyle(color: Color(0xFFDBEAFE))),
                const SizedBox(height: 3),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityChart extends StatelessWidget {
  const _ActivityChart({required this.scores});

  final List<double> scores;

  @override
  Widget build(BuildContext context) {
    final recent = scores.reversed.take(7).toList().reversed.toList();
    final bars = recent.isEmpty ? List<double>.filled(7, 0) : recent;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Activity', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              recent.isEmpty ? 'No quiz activity yet.' : 'Recent quiz scores',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: bars.asMap().entries.map((entry) {
                  final active = entry.value > 0;
                  final height = active ? 18 + (entry.value.clamp(0, 100) * 0.58) : 8.0;
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 18,
                        height: height,
                        decoration: BoxDecoration(
                          color: active ? const Color(0xFF4F46E5) : const Color(0xFFE2E8F0),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('${entry.key + 1}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressMetric extends StatelessWidget {
  const _ProgressMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
