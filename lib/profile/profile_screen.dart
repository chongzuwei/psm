import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.user, required this.firebaseReady});

  final User user;
  final bool firebaseReady;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _displayNameController;
  late final TextEditingController _bioController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController(text: widget.user.displayName ?? '');
    _bioController = TextEditingController();
    if (widget.firebaseReady) {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.user.uid).get();
    final data = doc.data();
    if (data != null) {
      _displayNameController.text = (data['displayName'] as String?) ?? _displayNameController.text;
      _bioController.text = (data['bio'] as String?) ?? '';
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!widget.firebaseReady) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Firebase not configured')));
      return;
    }

    setState(() => _isSaving = true);
    try {
      final profileRef = FirebaseFirestore.instance.collection('users').doc(widget.user.uid);
      final payload = {
        'displayName': _displayNameController.text.trim(),
        'bio': _bioController.text.trim(),
        'lastUpdatedAt': FieldValue.serverTimestamp(),
      };
      await profileRef.set(payload, SetOptions(merge: true));

      // Update FirebaseAuth displayName as well
      await widget.user.updateDisplayName(_displayNameController.text.trim());
      await widget.user.reload();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved')));
        Navigator.of(context).pop();
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        final message = error.code == 'permission-denied'
            ? 'Profile update permission was denied.'
            : 'Save failed (${error.code}).';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $error')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _formKey,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Personal details', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _displayNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v?.trim().isEmpty ?? true) ? 'Enter a display name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: widget.user.email ?? '',
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Email address',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bioController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'About you (optional)',
                    hintText: 'Tell the school a little about yourself',
                    prefixIcon: Icon(Icons.notes_outlined),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_isSaving ? 'Saving...' : 'Save changes'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
