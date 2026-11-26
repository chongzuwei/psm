import 'dart:typed_data';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;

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
  String? _photoUrl;
  XFile? _pickedImage;
  Uint8List? _pickedBytes;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController(text: widget.user.displayName ?? '');
    _bioController = TextEditingController();
    if (widget.firebaseReady) {
      _loadProfile();
    }
    _photoUrl = widget.user.photoURL;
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

      // If a new image was picked, process (center-crop & resize) then upload it and save URL
      if (_pickedBytes != null) {
        final processed = _processImage(_pickedBytes!);
        final ref = FirebaseStorage.instance.ref().child('avatars/${widget.user.uid}.jpg');
        await ref.putData(processed, SettableMetadata(contentType: 'image/jpeg'));
        final url = await ref.getDownloadURL();
        await FirebaseFirestore.instance.collection('users').doc(widget.user.uid).set({
          'photoURL': url,
        }, SetOptions(merge: true));
        await widget.user.updatePhotoURL(url);
        await widget.user.reload();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved')));
        Navigator.of(context).pop();
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        final message = error.code == 'permission-denied'
            ? 'Photo upload permission was denied. Deploy the latest Storage rules and try again.'
            : 'Save failed (${error.code}).';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $error')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _pickedImage = picked;
        _pickedBytes = bytes;
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Image pick failed: $e')));
    }
  }

  // Process image bytes: center-crop to square and resize to 512px
  Uint8List _processImage(Uint8List input) {
    try {
      final original = img.decodeImage(input);
      if (original == null) return input;
      final w = original.width;
      final h = original.height;
      final side = min(w, h);
      final x = ((w - side) / 2).round();
      final y = ((h - side) / 2).round();
      final cropped = img.copyCrop(original, x: x, y: y, width: side, height: side);
      final resized = img.copyResize(cropped, width: 512, height: 512, interpolation: img.Interpolation.cubic);
      final jpg = img.encodeJpg(resized, quality: 85);
      return Uint8List.fromList(jpg);
    } catch (_) {
      return input;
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
                Center(
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 52,
                        backgroundColor: const Color(0xFFE0F2FE),
                        backgroundImage: _pickedBytes != null
                            ? MemoryImage(_pickedBytes!)
                            : (_photoUrl != null
                                ? NetworkImage(_photoUrl!) as ImageProvider
                                : null),
                        child: _pickedBytes == null && _photoUrl == null
                            ? const Icon(Icons.person, size: 52, color: Color(0xFF0369A1))
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Material(
                          color: Theme.of(context).colorScheme.primary,
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: 'Change profile photo',
                            onPressed: _pickImage,
                            color: Colors.white,
                            icon: const Icon(Icons.camera_alt_outlined, size: 19),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    _pickedImage == null ? 'Add a profile photo' : 'New photo selected',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 24),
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
