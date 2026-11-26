import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class LearningResourcesScreen extends StatefulWidget {
  const LearningResourcesScreen({
    super.key,
    required this.user,
    required this.canManage,
    this.canDelete = false,
    this.canUpload = false,
  });

  final User? user;
  final bool canManage;
  final bool canDelete;
  final bool canUpload;

  @override
  State<LearningResourcesScreen> createState() => _LearningResourcesScreenState();
}

class _LearningResourcesScreenState extends State<LearningResourcesScreen> {
  final _searchController = TextEditingController();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _resourceUrlController = TextEditingController();
  String _sort = 'Newest';

  @override
  void dispose() {
    _searchController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _resourceUrlController.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    final title = _titleController.text.trim();
    final resourceUrl = _resourceUrlController.text.trim();
    final user = widget.user;
    if (title.isEmpty || resourceUrl.isEmpty || user == null) {
      _showMessage('Enter a title and paste a document link.');
      return;
    }
    final parsedUrl = Uri.tryParse(resourceUrl);
    if (parsedUrl?.hasScheme != true || parsedUrl?.host.isEmpty != false) {
      _showMessage('Enter a complete link starting with https://.');
      return;
    }

    try {
      final resourceId = FirebaseFirestore.instance.collection('learning_resources').doc().id;
      await FirebaseFirestore.instance.collection('learning_resources').doc(resourceId).set({
        'title': title,
        'description': _descriptionController.text.trim(),
        'downloadUrl': resourceUrl,
        'source': 'external_link',
        'ownerId': user.uid,
        'ownerName': user.displayName ?? user.email ?? 'Teacher',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      _titleController.clear();
      _descriptionController.clear();
      _resourceUrlController.clear();
      _showMessage('Resource link saved successfully.');
    } on FirebaseException catch (error) {
      if (mounted) _showMessage('Could not save resource (${error.code}).');
    } catch (_) {
      if (mounted) _showMessage('Could not save resource.');
    }
  }

  Future<void> _deleteResource(QueryDocumentSnapshot<Map<String, dynamic>> document) async {
    final data = document.data();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete resource?'),
        content: Text('Remove "${data['title'] ?? data['fileName'] ?? 'this resource'}" from learning materials?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await document.reference.delete();
      if (mounted) _showMessage('Resource deleted.');
    } catch (error) {
      if (mounted) _showMessage('Delete failed: $error');
    }
  }

  Future<void> _openResource(String? url) async {
    if (url == null || !await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      _showMessage('Unable to open this resource.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final resources = FirebaseFirestore.instance
        .collection('learning_resources')
        .orderBy('createdAt', descending: true)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: Text(widget.canUpload ? 'My courses' : 'Learning courses')),
      floatingActionButton: widget.canUpload
          ? FloatingActionButton.extended(
              onPressed: _showUploadSheet,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Upload'),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: resources,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load learning resources.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final query = _searchController.text.trim().toLowerCase();
          final documents = [...?snapshot.data?.docs]
            .where((document) {
              if (query.isEmpty) return true;
              final data = document.data();
              final title = (data['title'] as String? ?? '').toLowerCase();
              final description = (data['description'] as String? ?? '').toLowerCase();
              return title.contains(query) || description.contains(query);
            })
            .toList();
          if (_sort == 'A-Z') {
            documents.sort((a, b) => _resourceTitle(a.data()).compareTo(_resourceTitle(b.data())));
          }
          if (documents.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                _CourseToolbar(
                  controller: _searchController,
                  sort: _sort,
                  onSearchChanged: (_) => setState(() {}),
                  onSortChanged: (value) => setState(() => _sort = value),
                ),
                const SizedBox(height: 48),
                const Icon(Icons.menu_book_outlined, size: 48, color: Color(0xFF94A3B8)),
                const SizedBox(height: 12),
                Center(child: Text(query.isEmpty ? 'No courses available yet.' : 'No courses match your search.')),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              _CourseToolbar(
                controller: _searchController,
                sort: _sort,
                onSearchChanged: (_) => setState(() {}),
                onSortChanged: (value) => setState(() => _sort = value),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900 ? 3 : constraints.maxWidth >= 560 ? 2 : 1;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: documents.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      mainAxisExtent: 330,
                    ),
                    itemBuilder: (context, index) => _ResourceCard(
                      data: documents[index].data(),
                      index: index,
                      canEdit: widget.canManage,
                      canDelete: widget.canDelete,
                      onOpen: () => _openResource(documents[index].data()['downloadUrl'] as String?),
                      onEdit: () => _editResource(documents[index]),
                      onDelete: () => _deleteResource(documents[index]),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  String _resourceTitle(Map<String, dynamic> data) =>
      (data['title'] as String? ?? data['fileName'] as String? ?? 'Untitled resource').toLowerCase();

  Future<void> _editResource(QueryDocumentSnapshot<Map<String, dynamic>> document) async {
    final data = document.data();
    final titleController = TextEditingController(text: data['title'] as String? ?? '');
    final descriptionController = TextEditingController(text: data['description'] as String? ?? '');
    final urlController = TextEditingController(text: data['downloadUrl'] as String? ?? '');

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit resource'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'Document link', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final title = titleController.text.trim();
              final url = urlController.text.trim();
              final parsedUrl = Uri.tryParse(url);
              if (title.isEmpty || parsedUrl?.hasScheme != true || parsedUrl?.host.isEmpty != false) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter a title and complete https:// document link.')),
                );
                return;
              }
              try {
                await document.reference.update({
                  'title': title,
                  'description': descriptionController.text.trim(),
                  'downloadUrl': url,
                  'updatedAt': FieldValue.serverTimestamp(),
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                if (mounted) _showMessage('Resource updated successfully.');
              } on FirebaseException catch (error) {
                if (mounted) _showMessage('Could not update resource (${error.code}).');
              }
            },
            child: const Text('Save changes'),
          ),
        ],
      ),
    );

    titleController.dispose();
    descriptionController.dispose();
    urlController.dispose();
    if (updated == true && mounted) setState(() {});
  }

  Future<void> _showUploadSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: StatefulBuilder(
          builder: (context, setSheetState) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Upload learning resource', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                TextField(controller: _titleController, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: _descriptionController, maxLines: 2, decoration: const InputDecoration(labelText: 'Description (optional)', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(
                  controller: _resourceUrlController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Google Drive / OneDrive document link *',
                    hintText: 'https://...',
                    prefixIcon: Icon(Icons.link),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    await _upload();
                    if (!context.mounted) return;
                    if (_resourceUrlController.text.isEmpty) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Save resource link'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CourseToolbar extends StatelessWidget {
  const _CourseToolbar({
    required this.controller,
    required this.sort,
    required this.onSearchChanged,
    required this.onSortChanged,
  });

  final TextEditingController controller;
  final String sort;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: constraints.maxWidth >= 560 ? 320 : constraints.maxWidth,
            child: TextField(
              controller: controller,
              onChanged: onSearchChanged,
              decoration: const InputDecoration(
                hintText: 'Search courses',
                prefixIcon: Icon(Icons.search),
                suffixIcon: Icon(Icons.tune_outlined),
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: sort,
            isDense: true,
            decoration: const InputDecoration(
              labelText: 'Sort',
              contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            items: const [
              DropdownMenuItem(value: 'Newest', child: Text('Newest')),
              DropdownMenuItem(value: 'A-Z', child: Text('A-Z')),
            ],
            onChanged: (value) {
              if (value != null) onSortChanged(value);
            },
          ),
        ],
      ),
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.data,
    required this.index,
    required this.canEdit,
    required this.canDelete,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> data;
  final int index;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final title = data['title'] as String? ?? data['fileName'] as String? ?? 'Untitled course';
    final description = data['description'] as String? ?? 'Learning material';
    final palette = [
      const Color(0xFF0F4C81),
      const Color(0xFF0F766E),
      const Color(0xFF7C3AED),
      const Color(0xFFB45309),
    ];
    final coverColor = palette[index % palette.length];
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 126,
            color: coverColor,
            padding: const EdgeInsets.all(16),
            child: Stack(
              children: [
                const Align(
                  alignment: Alignment.center,
                  child: Icon(Icons.menu_book_rounded, size: 54, color: Colors.white70),
                ),
                Align(
                  alignment: Alignment.topLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('COURSE', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
                if (canEdit || canDelete)
                  Align(
                    alignment: Alignment.topRight,
                    child: PopupMenuButton<String>(
                      color: Colors.white,
                      iconColor: Colors.white,
                      onSelected: (value) {
                        if (value == 'edit') onEdit();
                        if (value == 'delete') onDelete();
                      },
                      itemBuilder: (_) => [
                        if (canEdit) const PopupMenuItem(value: 'edit', child: Text('Edit course')),
                        if (canDelete) const PopupMenuItem(value: 'delete', child: Text('Delete course')),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(description, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const Spacer(),
                  Row(
                    children: [
                      const Icon(Icons.link_outlined, size: 16, color: Color(0xFF627D98)),
                      const SizedBox(width: 5),
                      Text('External learning resource', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: const Text('Open course'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
