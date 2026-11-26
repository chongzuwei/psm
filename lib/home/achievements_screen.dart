import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final attempts = FirebaseFirestore.instance
        .collection('attempts')
        .where('studentId', isEqualTo: user.uid)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: attempts,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load achievements.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final records = [...?snapshot.data?.docs]
            ..sort((a, b) => _date(b).compareTo(_date(a)));
          final scores = records
              .map((record) => _score(record))
              .whereType<double>()
              .toList();
            final double average = scores.isEmpty
              ? 0
              : (scores.reduce((a, b) => a + b) / scores.length).toDouble();
          final perfect = scores.any((score) => score >= 100);
          final milestones = [
            _Milestone(
              'First steps',
              'Complete your first quiz',
              records.isNotEmpty,
              Icons.flag_outlined,
              records.length,
              1,
            ),
            _Milestone(
              'Quiz explorer',
              'Complete 3 quizzes',
              records.length >= 3,
              Icons.explore_outlined,
              records.length,
              3,
            ),
            _Milestone(
              'High achiever',
              'Reach an average score of 80%',
              average >= 80,
              Icons.school_outlined,
              average.round(),
              80,
            ),
            _Milestone(
              'Perfect score',
              'Get 100% on a quiz',
              perfect,
              Icons.workspace_premium_outlined,
              perfect ? 1 : 0,
              1,
            ),
          ];
          final earned = milestones
              .where((milestone) => milestone.earned)
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              _AchievementHeader(
                earned: earned,
                total: milestones.length,
                quizCount: records.length,
                average: average,
              ),
              const SizedBox(height: 20),
              Text(
                'Your badges',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 600 ? 4 : 2;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: milestones.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: 150,
                    ),
                    itemBuilder: (context, index) => _AchievementBadge(
                      milestone: milestones[index],
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              _LatestAchievementCard(milestones: milestones, earned: earned),
              if (records.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Recent quiz results',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ...records.take(5).map((record) {
                  final data = record.data();
                  final score = _score(record);
                  return ListTile(
                    leading: const Icon(Icons.quiz_outlined),
                    title: Text(data['quizTitle'] as String? ?? 'Quiz'),
                    subtitle: Text(_dateLabel(_date(record))),
                    trailing: Text(
                      '${score?.toStringAsFixed(0) ?? '--'}%',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  );
                }),
              ],
            ],
          );
        },
      ),
    );
  }

  static double? _score(QueryDocumentSnapshot<Map<String, dynamic>> record) =>
      record.data()['score'] is num
      ? (record.data()['score'] as num).toDouble()
      : null;
  static DateTime _date(QueryDocumentSnapshot<Map<String, dynamic>> record) =>
      record.data()['submittedAt'] is Timestamp
      ? (record.data()['submittedAt'] as Timestamp).toDate()
      : DateTime.fromMillisecondsSinceEpoch(0);
  static String _dateLabel(DateTime date) => date.millisecondsSinceEpoch == 0
      ? 'Date unavailable'
      : '${date.day}/${date.month}/${date.year}';
}

class _AchievementHeader extends StatelessWidget {
  const _AchievementHeader({
    required this.earned,
    required this.total,
    required this.quizCount,
    required this.average,
  });

  final int earned;
  final int total;
  final int quizCount;
  final double average;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                'VIP achievements',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '$earned of $total badges earned',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$quizCount quizzes completed  |  ${average == 0 ? '--' : '${average.toStringAsFixed(0)}%'} average score',
            style: const TextStyle(color: Color(0xFFEDE9FE)),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : earned / total,
              minHeight: 10,
              backgroundColor: Colors.white30,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFC857)),
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementBadge extends StatelessWidget {
  const _AchievementBadge({required this.milestone});

  final _Milestone milestone;

  @override
  Widget build(BuildContext context) {
    final color = milestone.earned
        ? const Color(0xFFFFC857)
        : const Color(0xFFE2E8F0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color,
              foregroundColor: milestone.earned
                  ? const Color(0xFF7C3AED)
                  : const Color(0xFF94A3B8),
              child: Icon(
                milestone.earned ? milestone.icon : Icons.lock_outline,
                size: 28,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              milestone.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              milestone.earned ? 'Earned' : '${milestone.current}/${milestone.target}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _LatestAchievementCard extends StatelessWidget {
  const _LatestAchievementCard({required this.milestones, required this.earned});

  final List<_Milestone> milestones;
  final int earned;

  @override
  Widget build(BuildContext context) {
    final latest = earned == 0
        ? milestones.first
        : milestones.firstWhere((milestone) => milestone.earned);
    return Card(
      color: const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: const Color(0xFFFFC857),
              foregroundColor: const Color(0xFF7C3AED),
              child: Icon(latest.earned ? latest.icon : Icons.lock_outline, size: 34),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    latest.earned ? 'Achievement unlocked' : 'Your next achievement',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(latest.earned ? latest.title : latest.description),
                  const SizedBox(height: 4),
                  Text(
                    latest.earned ? '+250 learning points' : '${latest.current}/${latest.target} completed',
                    style: const TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Milestone {
  const _Milestone(
    this.title,
    this.description,
    this.earned,
    this.icon,
    this.current,
    this.target,
  );
  final String title;
  final String description;
  final bool earned;
  final IconData icon;
  final int current;
  final int target;
}

