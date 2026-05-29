import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../core/app_theme.dart';
import '../core/app_models.dart';

class ProfileTab extends StatefulWidget {
  final UserData user;
  final VoidCallback onEditPressed;

  const ProfileTab({super.key, required this.user, required this.onEditPressed});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _isWatchConnected = false;
  String? _profileImageUrl;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    _checkWatchConnection();
    _loadProfileImage();
  }

  // ==========================================
  // NOU: Verifică dacă ceasul e conectat
  // Citim din Firestore dacă există o sesiune recentă de pe ceas
  // ==========================================
  Future<void> _checkWatchConnection() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('active_session')
          .doc('current')
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        final isActive = data['isActive'] as bool? ?? false;
        final startedBy = data['startedBy'] as String? ?? '';
        if (mounted) {
          setState(() => _isWatchConnected = isActive && startedBy == 'watch');
        }
      }

      // Verificăm și dacă ceasul a trimis date recent (în ultimele 5 minute)
      final workouts = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('workouts')
          .where('source', isEqualTo: 'watch')
          .orderBy('date', descending: true)
          .limit(1)
          .get();

      if (workouts.docs.isNotEmpty) {
        final lastWatch = (workouts.docs.first.data()['date'] as Timestamp).toDate();
        final diff = DateTime.now().difference(lastWatch);
        if (mounted && diff.inMinutes < 60) {
          setState(() => _isWatchConnected = true);
        }
      }
    } catch (_) {}
  }

  // ==========================================
  // NOU: Încarcă poza de profil din Firestore
  // ==========================================
  Future<void> _loadProfileImage() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (doc.exists && mounted) {
        final url = doc.data()?['profileImageUrl'] as String?;
        setState(() => _profileImageUrl = url);
      }
    } catch (_) {}
  }

  // ==========================================
  // NOU: Selectează și uploadează poza de profil
  // Salvează local ȘI în Firebase Storage
  // ==========================================
  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;

    setState(() => _isUploadingImage = true);

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      final file = File(picked.path);

      // Upload în Firebase Storage
      final ref = FirebaseStorage.instance.ref().child('profile_images/$uid.jpg');
      await ref.putFile(file);
      final downloadUrl = await ref.getDownloadURL();

      // Salvăm URL-ul în Firestore
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'profileImageUrl': downloadUrl,
      });

      if (mounted) setState(() => _profileImageUrl = downloadUrl);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Poza de profil actualizată!', style: TextStyle(color: Colors.black)),
            backgroundColor: AppColors.neonGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Eroare la upload: $e', style: const TextStyle(color: Colors.white)),
            backgroundColor: AppColors.neonRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            buildAppHeader(context),
            const SizedBox(height: 20),

            // ==========================================
            // NOU: Avatar cu poză de profil reală
            // ==========================================
            GestureDetector(
              onTap: _isUploadingImage ? null : _pickAndUploadImage,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: 90, height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.circleBg(context),
                      border: Border.all(color: AppColors.neonBlue, width: 2),
                    ),
                    child: _isUploadingImage
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: CircularProgressIndicator(color: AppColors.neonBlue, strokeWidth: 2),
                          )
                        : ClipOval(
                            child: _profileImageUrl != null
                                ? Image.network(
                                    _profileImageUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        Icon(Icons.person, size: 45, color: AppColors.neonBlue),
                                  )
                                : Icon(Icons.person, size: 45, color: AppColors.neonBlue),
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: AppColors.neonGreen, shape: BoxShape.circle),
                    child: const Icon(Icons.camera_alt, color: Colors.black, size: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),

            Text(widget.user.name,
                style: TextStyle(color: AppColors.textMain(context), fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 30),

            Container(
              padding: const EdgeInsets.all(20),
              decoration: ShapeDecoration(
                color: AppColors.cardBg(context),
                shape: BeveledRectangleBorder(
                    borderRadius: BorderRadius.circular(15), side: BorderSide(color: AppColors.border(context))),
              ),
              child: Column(children: [
                _profileRow(Icons.cake, 'Vârstă Cronologică', '${widget.user.age} ani', context),
                Divider(color: AppColors.border(context), height: 20),
                _profileRow(Icons.favorite, 'Puls Repaus setat', '${widget.user.restingHr} bpm', context),
              ]),
            ),
            const SizedBox(height: 20),

            // ==========================================
            // NOU: Card ceas — apare/dispare dinamic
            // ==========================================
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: _isWatchConnected
                  ? Container(
                      key: const ValueKey('watch_connected'),
                      padding: const EdgeInsets.all(16),
                      decoration: ShapeDecoration(
                        color: AppColors.cardBg(context),
                        shape: BeveledRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: AppColors.neonGreen.withValues(alpha: 0.3))),
                      ),
                      child: Row(children: [
                        Icon(Icons.watch, color: AppColors.neonGreen, size: 30),
                        const SizedBox(width: 15),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Dispozitiv Conectat', style: TextStyle(color: AppColors.textSub(context), fontSize: 12)),
                          Text('Galaxy Watch 5 Pro',
                              style: TextStyle(color: AppColors.textMain(context), fontWeight: FontWeight.bold)),
                        ])),
                        Row(children: [
                          Container(
                            width: 8, height: 8,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.neonGreen),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.check_circle, color: AppColors.neonGreen),
                        ]),
                      ]),
                    )
                  : Container(
                      key: const ValueKey('watch_disconnected'),
                      padding: const EdgeInsets.all(16),
                      decoration: ShapeDecoration(
                        color: AppColors.cardBg(context),
                        shape: BeveledRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: AppColors.border(context))),
                      ),
                      child: Row(children: [
                        Icon(Icons.watch_off, color: AppColors.textMuted(context), size: 30),
                        const SizedBox(width: 15),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Niciun dispozitiv conectat',
                              style: TextStyle(color: AppColors.textSub(context), fontSize: 12)),
                          Text('Pornește o sesiune de pe ceas',
                              style: TextStyle(color: AppColors.textMuted(context), fontSize: 11)),
                        ])),
                        Icon(Icons.bluetooth_disabled, color: AppColors.textMuted(context)),
                      ]),
                    ),
            ),

            const Spacer(),
            SizedBox(
              width: double.infinity, height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.neonBlue.withValues(alpha: 0.1),
                  side: BorderSide(color: AppColors.neonBlue, width: 2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
                onPressed: widget.onEditPressed,
                icon: Icon(Icons.edit, color: AppColors.neonBlue),
                label: Text('EDITEAZĂ PROFILUL',
                    style: TextStyle(color: AppColors.neonBlue, fontWeight: FontWeight.bold, letterSpacing: 1)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileRow(IconData icon, String title, String value, BuildContext ctx) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(children: [
          Icon(icon, color: AppColors.neonGreen, size: 20),
          const SizedBox(width: 15),
          Text(title, style: TextStyle(color: AppColors.textMedium(ctx), fontSize: 16)),
        ]),
        Text(value, style: TextStyle(color: AppColors.textMain(ctx), fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }
}