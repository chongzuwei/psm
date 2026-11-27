import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../auth/admin_accounts.dart';
import '../profile/profile_screen.dart';
import 'admin_user_management_screen.dart';
import 'ai_chat_screen.dart';
import 'achievements_screen.dart';
import 'feedback_analytics_screen.dart';
import 'feedback_submission_screen.dart';
import 'learning_resources_screen.dart';
import 'messages_screen.dart';
import 'quiz_management_screen.dart';
import 'quiz_play_screen.dart';
import 'progress_tracking_screen.dart';
import 'schedule_availability_screen.dart';

class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({
    super.key,
    required this.user,
    required this.firebaseReady,
  });

  final User user;
  final bool firebaseReady;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final status = (data?['status'] as String?)?.trim().toLowerCase();
        if (status == 'inactive') {
          return _InactiveAccountScreen(user: user);
        }
        if (status == 'pending_review') {
          return _PendingReviewScreen(user: user);
        }

        final role = _resolveRole(data, user);
        final displayName = (data?['displayName'] as String?)?.trim();

        if (role == null) {
          return _MissingRoleScreen(user: user);
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(_dashboardTitle(role)),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Account menu',
                icon: const Icon(Icons.account_circle_outlined),
                onSelected: (value) async {
                  if (value == 'profile') {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProfileScreen(
                          user: user,
                          firebaseReady: firebaseReady,
                        ),
                      ),
                    );
                  } else if (value == 'sign_out') {
                    await FirebaseAuth.instance.signOut();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'profile',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.person_outline),
                      title: Text('Edit profile'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'sign_out',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.logout),
                      title: Text('Sign out'),
                    ),
                  ),
                ],
              ),
              if (role == 'admin')
                IconButton(
                  tooltip: 'Manage users',
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AdminUserManagementScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.supervisor_account_outlined),
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  _WelcomeCard(
                    role: role,
                    displayName: displayName,
                    email: user.email,
                  ),
                  const SizedBox(height: 16),
                  _HomeAnalysis(user: user, role: role),
                  const SizedBox(height: 24),
                  if (role == 'student' || role == 'teacher' || role == 'admin') ...[
                    Text(
                      role == 'student' ? 'Your timetable' : 'Your schedule',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    ScheduleAvailabilitySummary(
                      isAdmin: role == 'admin',
                      isStudent: role == 'student',
                      canManage: role == 'admin' || role == 'teacher',
                      onManagePressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ScheduleAvailabilityScreen(role: role),
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    _nextStepsTitle(role),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cards = _roleCards(role, context);
                      final columns = constraints.maxWidth >= 720 ? 2 : 1;
                      if (columns == 1) {
                        return Column(children: cards);
                      }
                      return GridView.count(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 0,
                        childAspectRatio: 3.2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        children: cards,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: _DashboardBottomNav(
            selectedIndex: 0,
            onHomePressed: () {},
            learningLabel: role == 'parent'
              ? 'Messages'
              : role == 'admin'
                ? 'Manage Users'
              : role == 'teacher'
                ? 'Resources'
              : 'Materials',
            materialsLabel: role == 'parent'
              ? 'Feedback'
              : role == 'admin'
                ? 'Resources'
              : role == 'teacher'
                ? 'Quizzes'
              : 'Play Quiz',
            thirdLabel: role == 'parent' ? 'Progress' : null,
            onLearningPressed: role == 'admin'
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _DashboardSectionRoute(
                        selectedIndex: 2,
                        child: const AdminUserManagementScreen(),
                        user: user,
                        firebaseReady: firebaseReady,
                        role: role,
                      ),
                    ));
                  }
                : role == 'parent'
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _DashboardSectionRoute(
                        selectedIndex: 1,
                        child: MessagesScreen(user: user, role: role),
                        user: user,
                        firebaseReady: firebaseReady,
                        role: role,
                      ),
                    ));
                  }
                : role == 'admin' || role == 'student' || role == 'teacher'
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _DashboardSectionRoute(
                        selectedIndex: 2,
                        child: role == 'teacher'
                            ? LearningResourcesScreen(
                                user: user,
                                canManage: true,
                                canDelete: true,
                                canUpload: true,
                              )
                            : role == 'admin'
                                ? LearningResourcesScreen(
                                    user: user,
                                    canManage: false,
                                    canDelete: true,
                                  )
                            : LearningResourcesScreen(
                                user: user,
                                canManage: false,
                              ),
                        user: user,
                        firebaseReady: firebaseReady,
                        role: role,
                      ),
                    ));
                  }
                : null,
            onMaterialsPressed: role == 'admin'
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _DashboardSectionRoute(
                        selectedIndex: 3,
                        child: LearningResourcesScreen(
                          user: user,
                          canManage: false,
                          canDelete: true,
                        ),
                        user: user,
                        firebaseReady: firebaseReady,
                        role: role,
                      ),
                    ));
                  }
                : role == 'parent'
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _DashboardSectionRoute(
                        selectedIndex: 2,
                        child: FeedbackSubmissionScreen(user: user, role: role),
                        user: user,
                        firebaseReady: firebaseReady,
                        role: role,
                      ),
                    ));
                  }
                : role == 'student' || role == 'teacher'
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _DashboardSectionRoute(
                        selectedIndex: 3,
                        child: role == 'teacher'
                          ? QuizManagementScreen(user: user)
                          : QuizPlayScreen(user: user),
                        user: user,
                        firebaseReady: firebaseReady,
                        role: role,
                      ),
                    ));
                  }
                : null,
            onSchedulePressed: role == 'parent'
              ? null
              : () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => _DashboardSectionRoute(
                  selectedIndex: 1,
                  child: ScheduleAvailabilityScreen(role: role),
                  user: user,
                  firebaseReady: firebaseReady,
                  role: role,
                ),
              ));
            },
            onThirdPressed: role == 'parent'
                ? () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _DashboardSectionRoute(
                        selectedIndex: 3,
                        child: ProgressTrackingScreen(user: user, role: role),
                        user: user,
                        firebaseReady: firebaseReady,
                        role: role,
                      ),
                    ));
                  }
                : null,
          ),
        );
      },
    );
  }

  String? _resolveRole(Map<String, dynamic>? data, User user) {
    final stored = (data?['role'] as String?)?.trim().toLowerCase();
    if (stored != null && stored.isNotEmpty) {
      return stored;
    }

    final email = user.email?.trim().toLowerCase();
    if (email != null && isBuiltInAdminEmail(email)) {
      return 'admin';
    }

    return null;
  }

  List<Widget> _roleCards(String role, BuildContext context) {
    switch (role) {
      case 'admin':
        return [
          _FeatureCard(
            title: 'Learning Materials',
            subtitle: 'Review and delete outdated modules.',
            icon: Icons.menu_book_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LearningResourcesScreen(
                    user: user,
                    canManage: false,
                    canDelete: true,
                  ),
                ),
              );
            },
          ),
        ];
      case 'teacher':
        return [
          _FeatureCard(
            title: 'Manage Quizzes',
            subtitle: 'Create and publish quizzes for students.',
            icon: Icons.quiz_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => QuizManagementScreen(user: user),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Upload Resources',
            subtitle: 'Share notes and study materials.',
            icon: Icons.upload_file_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LearningResourcesScreen(
                    user: user,
                    canManage: true,
                    canDelete: true,
                    canUpload: true,
                  ),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Parent Messaging',
            subtitle: 'Send updates and discuss student progress.',
            icon: Icons.forum_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MessagesScreen(user: user, role: role),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Feedback and Analytics',
            subtitle: 'Review student feedback and class performance.',
            icon: Icons.insights_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FeedbackAnalyticsScreen(user: user),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Progress Tracking',
            subtitle: 'Monitor student performance and results.',
            icon: Icons.trending_up_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ProgressTrackingScreen(user: user, role: role),
                ),
              );
            },
          ),
        ];
      case 'parent':
        return [
          _FeatureCard(
            title: 'Teacher Messaging',
            subtitle: 'Communicate with teachers about progress.',
            icon: Icons.chat_bubble_outline,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MessagesScreen(user: user, role: role),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Give Feedback',
            subtitle: 'Rate a lesson and help your teacher improve.',
            icon: Icons.rate_review_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      FeedbackSubmissionScreen(user: user, role: role),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Progress Tracking',
            subtitle: 'Monitor child achievements and results.',
            icon: Icons.trending_up_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ProgressTrackingScreen(user: user, role: role),
                ),
              );
            },
          ),
        ];
      case 'student':
        return [
          _FeatureCard(
            title: 'Learning Materials',
            subtitle: 'Open resources for lessons and revision.',
            icon: Icons.library_books_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      LearningResourcesScreen(user: user, canManage: false),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Achievements',
            subtitle: 'Track badges, points, and progress.',
            icon: Icons.emoji_events_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AchievementsScreen(user: user),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Ask AI',
            subtitle: 'Ask questions when you need help with answers.',
            icon: Icons.smart_toy_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AiChatScreen(
                    studentId: user.uid,
                    firebaseReady: firebaseReady,
                  ),
                ),
              );
            },
          ),
          _FeatureCard(
            title: 'Give Feedback',
            subtitle: 'Rate a lesson and help your teacher improve.',
            icon: Icons.rate_review_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      FeedbackSubmissionScreen(user: user, role: role),
                ),
              );
            },
          ),
        ];
      default:
        return const [
          _FeatureCard(
            title: 'Access Pending',
            subtitle: 'Your role is not recognized yet. Contact admin.',
            icon: Icons.warning_amber_outlined,
          ),
        ];
    }
  }

  String _dashboardTitle(String role) {
    switch (role) {
      case 'admin':
        return 'School overview';
      case 'teacher':
        return 'My classroom';
      case 'parent':
        return 'Family overview';
      default:
        return 'My learning';
    }
  }

  String _nextStepsTitle(String role) {
    switch (role) {
      case 'admin':
        return 'School tasks';
      case 'teacher':
        return 'Today\'s teaching tools';
      case 'parent':
        return 'Your child\'s updates';
      default:
        return 'Keep learning';
    }
  }
}

class _HomeAnalysis extends StatelessWidget {
  const _HomeAnalysis({required this.user, required this.role});

  final User user;
  final String role;

  @override
  Widget build(BuildContext context) {
    final email = user.email?.trim().toLowerCase() ?? '';
    late final Stream<QuerySnapshot<Map<String, dynamic>>> firstStream;
    late final Stream<QuerySnapshot<Map<String, dynamic>>> secondStream;
    late final String firstLabel;
    late final String secondLabel;
    late final IconData firstIcon;
    late final IconData secondIcon;

    switch (role) {
      case 'admin':
        firstStream = FirebaseFirestore.instance.collection('users').snapshots();
        secondStream = FirebaseFirestore.instance
            .collection('schedules')
            .snapshots();
        firstLabel = 'Total users';
        secondLabel = 'Schedule slots';
        firstIcon = Icons.people_outline;
        secondIcon = Icons.calendar_today_outlined;
        break;
      case 'teacher':
        firstStream = FirebaseFirestore.instance
            .collection('attempts')
            .where('teacherId', isEqualTo: user.uid)
            .snapshots();
        secondStream = FirebaseFirestore.instance
            .collection('feedback')
            .where('teacherId', isEqualTo: user.uid)
            .snapshots();
        firstLabel = 'Quiz attempts';
        secondLabel = 'Feedback received';
        firstIcon = Icons.assignment_turned_in_outlined;
        secondIcon = Icons.forum_outlined;
        break;
      case 'student':
        firstStream = FirebaseFirestore.instance
            .collection('attempts')
            .where('studentId', isEqualTo: user.uid)
            .snapshots();
        secondStream = FirebaseFirestore.instance
            .collection('schedules')
            .snapshots();
        firstLabel = 'Quizzes completed';
        secondLabel = 'Available sessions';
        firstIcon = Icons.school_outlined;
        secondIcon = Icons.event_available_outlined;
        break;
      default:
        firstStream = FirebaseFirestore.instance
            .collection('messages')
            .where('recipientEmail', isEqualTo: email)
            .snapshots();
        secondStream = FirebaseFirestore.instance
            .collection('schedules')
            .snapshots();
        firstLabel = 'New messages';
        secondLabel = 'Schedule slots';
        firstIcon = Icons.markunread_outlined;
        secondIcon = Icons.calendar_today_outlined;
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firstStream,
      builder: (context, firstSnapshot) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: secondStream,
          builder: (context, secondSnapshot) {
            final loading = firstSnapshot.connectionState == ConnectionState.waiting ||
                secondSnapshot.connectionState == ConnectionState.waiting;
            final hasError = firstSnapshot.hasError || secondSnapshot.hasError;
            final firstDocs = firstSnapshot.data?.docs ?? const [];
            final secondDocs = secondSnapshot.data?.docs ?? const [];
            final firstValue = role == 'admin'
                ? firstDocs.where((doc) => doc.data()['status'] != 'inactive').length
                : firstDocs.length;
            final secondValue = secondDocs
                .where((doc) => doc.data()['active'] != false)
                .length;

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('At a glance', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      hasError
                          ? 'Some summary data is unavailable right now.'
                          : loading
                              ? 'Loading your latest activity...'
                              : role == 'parent'
                                  ? 'Keep up with school updates and your schedule.'
                                  : 'Your most useful numbers for today.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    if (loading)
                      const LinearProgressIndicator(minHeight: 4)
                    else
                      Row(
                        children: [
                          Expanded(
                            child: _HomeMetric(
                              label: firstLabel,
                              value: hasError ? '0' : '$firstValue',
                              icon: firstIcon,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _HomeMetric(
                              label: secondLabel,
                              value: hasError ? '0' : '$secondValue',
                              icon: secondIcon,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _HomeMetric extends StatelessWidget {
  const _HomeMetric({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF0369A1)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF102A43),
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

class _DashboardSectionRoute extends StatelessWidget {
  const _DashboardSectionRoute({
    required this.child,
    required this.selectedIndex,
    required this.user,
    required this.firebaseReady,
    required this.role,
  });

  final Widget child;
  final int selectedIndex;
  final User user;
  final bool firebaseReady;
  final String role;

  void _replaceWith(BuildContext context, Widget page, int index) {
    if (index == selectedIndex) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => _DashboardSectionRoute(
          child: page,
          selectedIndex: index,
          user: user,
          firebaseReady: firebaseReady,
          role: role,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: _DashboardBottomNav(
        selectedIndex: selectedIndex,
        learningLabel: role == 'parent'
          ? 'Messages'
          : role == 'admin'
            ? 'Manage Users'
          : role == 'teacher'
            ? 'Resources'
            : 'Materials',
        materialsLabel: role == 'parent'
          ? 'Feedback'
          : role == 'admin'
            ? 'Resources'
          : role == 'teacher'
            ? 'Quizzes'
            : 'Play Quiz',
        thirdLabel: role == 'parent' ? 'Progress' : null,
        onHomePressed: () => Navigator.of(context).pop(),
        onLearningPressed: role == 'admin'
          ? () => _replaceWith(context, const AdminUserManagementScreen(), 2)
          : role == 'parent'
          ? () => _replaceWith(context, MessagesScreen(user: user, role: role), 1)
            : role == 'admin' || role == 'student' || role == 'teacher'
            ? () => _replaceWith(
                context,
                role == 'teacher'
                    ? LearningResourcesScreen(
                        user: user,
                        canManage: true,
                        canDelete: true,
                        canUpload: true,
                      )
                    : role == 'admin'
                        ? LearningResourcesScreen(
                            user: user,
                            canManage: false,
                            canDelete: true,
                          )
                        : LearningResourcesScreen(user: user, canManage: false),
                2,
              )
            : null,
        onMaterialsPressed: role == 'admin'
          ? () => _replaceWith(
              context,
              LearningResourcesScreen(
                user: user,
                canManage: false,
                canDelete: true,
              ),
              3,
            )
          : role == 'parent'
          ? () => _replaceWith(context, FeedbackSubmissionScreen(user: user, role: role), 2)
          : role == 'student' || role == 'teacher'
            ? () => _replaceWith(
                context,
                role == 'teacher'
                    ? QuizManagementScreen(user: user)
                    : QuizPlayScreen(user: user),
                3,
              )
            : null,
        onSchedulePressed: role == 'parent'
            ? null
            : () => _replaceWith(
                context,
                ScheduleAvailabilityScreen(role: role),
                1,
              ),
        onThirdPressed: role == 'parent'
            ? () => _replaceWith(context, ProgressTrackingScreen(user: user, role: role), 3)
            : null,
      ),
    );
  }
}

class _DashboardBottomNav extends StatelessWidget {
  const _DashboardBottomNav({
    required this.selectedIndex,
    required this.learningLabel,
    required this.materialsLabel,
    required this.thirdLabel,
    required this.onHomePressed,
    required this.onLearningPressed,
    required this.onMaterialsPressed,
    required this.onSchedulePressed,
    required this.onThirdPressed,
  });

  final int selectedIndex;
  final String learningLabel;
  final String materialsLabel;
  final String? thirdLabel;
  final VoidCallback onHomePressed;
  final VoidCallback? onLearningPressed;
  final VoidCallback? onMaterialsPressed;
  final VoidCallback? onSchedulePressed;
  final VoidCallback? onThirdPressed;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        height: 58,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFF0868E8),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x220F62C9),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: _BottomNavItem(
                label: 'Home',
                icon: Icons.home_rounded,
                selected: selectedIndex == 0,
                onTap: onHomePressed,
              ),
            ),
            if (onSchedulePressed != null)
              Expanded(
                child: _BottomNavItem(
                  label: 'Hours',
                  icon: Icons.calendar_month_rounded,
                  selected: selectedIndex == 1,
                  onTap: onSchedulePressed!,
                ),
              ),
            if (onLearningPressed != null)
              Expanded(
                child: _BottomNavItem(
                  label: learningLabel,
                  icon: Icons.menu_book_rounded,
                  selected: selectedIndex == (thirdLabel == null ? 2 : 1),
                  onTap: onLearningPressed!,
                ),
              ),
            if (onMaterialsPressed != null)
              Expanded(
                child: _BottomNavItem(
                  label: materialsLabel,
                  icon: Icons.sports_esports_rounded,
                  selected: selectedIndex == (thirdLabel == null ? 3 : 2),
                  onTap: onMaterialsPressed!,
                ),
              ),
            if (onThirdPressed != null)
              Expanded(
                child: _BottomNavItem(
                  label: thirdLabel ?? 'More',
                  icon: Icons.trending_up_rounded,
                  selected: selectedIndex == 3,
                  onTap: onThirdPressed!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showLabel = selected && constraints.maxWidth >= 76;
        final content = Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            if (showLabel) ...[
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        );

        return Semantics(
          button: true,
          label: label,
          selected: selected,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: IconTheme(
                  data: IconThemeData(
                    color: selected ? const Color(0xFF0868E8) : Colors.white,
                  ),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: selected ? const Color(0xFF0868E8) : Colors.white,
                    ),
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({
    required this.role,
    required this.displayName,
    required this.email,
  });

  final String role;
  final String? displayName;
  final String? email;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Good morning, ${displayName?.isNotEmpty == true ? displayName : (email ?? 'User')}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Role: ${role[0].toUpperCase()}${role.substring(1)}',
            style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.blue.shade50),
      ),
      child: ListTile(
        onTap: onTap,
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE0E7FF),
          child: Icon(icon, color: const Color(0xFF1D4ED8)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
      ),
    );
  }
}

class ScheduleAvailabilitySummary extends StatelessWidget {
  const ScheduleAvailabilitySummary({
    super.key,
    required this.isAdmin,
    required this.canManage,
    this.isStudent = false,
    required this.onManagePressed,
  });

  final bool isAdmin;
  final bool canManage;
  final bool isStudent;
  final VoidCallback onManagePressed;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('schedules')
          .snapshots(),
      builder: (context, snapshot) {
        final slots = (snapshot.data?.docs ?? const [])
            .where((doc) => doc.data()['active'] != false)
            .toList()
          ..sort((a, b) {
            final aData = a.data();
            final bData = b.data();
            final aSort = aData['sortKey'] as int?;
            final bSort = bData['sortKey'] as int?;
            if (aSort != null && bSort != null) {
              return aSort.compareTo(bSort);
            }
            final aDay = aData['dayIndex'] as int? ?? 7;
            final bDay = bData['dayIndex'] as int? ?? 7;
            if (aDay != bDay) {
              return aDay.compareTo(bDay);
            }
            final aTime = aData['startMinutes'] as int? ?? 1440;
            final bTime = bData['startMinutes'] as int? ?? 1440;
            return aTime.compareTo(bTime);
          });

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.blue.shade100),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: const Color(0xFFE0E7FF),
                      child: const Icon(
                        Icons.calendar_month_outlined,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isStudent ? 'Your timetable' : 'Teaching Hours',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            isStudent
                                ? 'Your published class schedule for the week.'
                                : 'Current availability shared with students and staff.',
                          ),
                        ],
                      ),
                    ),
                    if (canManage)
                      TextButton.icon(
                        onPressed: onManagePressed,
                        icon: const Icon(Icons.edit_calendar_outlined),
                        label: const Text('Manage'),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (slots.isEmpty)
                  Text(
                    isStudent
                        ? 'No timetable has been published yet.'
                        : isAdmin
                        ? 'No availability slots configured yet. Add teaching hours for the week.'
                        : 'No teaching hours have been published yet.',
                    style: TextStyle(color: Colors.grey.shade700),
                  )
                else
                  Column(
                    children: slots
                        .map((doc) => _ScheduleSlotTile(data: doc.data()))
                        .toList(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ScheduleSlotTile extends StatelessWidget {
  const _ScheduleSlotTile({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final day = (data['dayLabel'] as String?)?.trim().isNotEmpty == true
        ? data['dayLabel'] as String
        : _dayLabel(data['dayIndex'] as int?);
    final start = (data['startTimeLabel'] as String?)?.trim() ?? '--:--';
    final end = (data['endTimeLabel'] as String?)?.trim() ?? '--:--';
    final note = (data['notes'] as String?)?.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.blue.shade50),
      ),
      child: Row(
        children: [
          const Icon(Icons.access_time_outlined, color: Color(0xFF1D4ED8)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$day · $start - $end',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (note != null && note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(note),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _dayLabel(int? index) {
    switch (index) {
      case 0:
        return 'Monday';
      case 1:
        return 'Tuesday';
      case 2:
        return 'Wednesday';
      case 3:
        return 'Thursday';
      case 4:
        return 'Friday';
      case 5:
        return 'Saturday';
      case 6:
        return 'Sunday';
      default:
        return 'Day';
    }
  }
}

class _MissingRoleScreen extends StatelessWidget {
  const _MissingRoleScreen({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Role Required'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 42,
                color: Color(0xFF334155),
              ),
              const SizedBox(height: 12),
              Text(
                'No role assigned for ${user.email ?? 'this account'}.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Ask an admin to assign a role in the users collection before accessing the dashboard.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InactiveAccountScreen extends StatelessWidget {
  const _InactiveAccountScreen({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Account Disabled'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.block_outlined,
                size: 42,
                color: Color(0xFF334155),
              ),
              const SizedBox(height: 12),
              Text(
                'This account has been disabled for ${user.email ?? 'sign-in'}.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Contact an administrator to restore access or update the account status.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingReviewScreen extends StatelessWidget {
  const _PendingReviewScreen({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Application Pending'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.hourglass_top_rounded,
                size: 48,
                color: Color(0xFF2563EB),
              ),
              const SizedBox(height: 12),
              Text(
                'Your teacher application is under review.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'An administrator will review your supporting document before granting dashboard access. Signed in as ${user.email ?? 'teacher'}.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
