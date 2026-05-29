import 'package:flutter/material.dart';
import 'dart:async'; // <- ADĂUGAT PENTRU SPION

import '../core/app_theme.dart';
import '../core/app_models.dart';
import '../screens/live_workout_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ActivitiesTab extends StatefulWidget {
  final UserData user;
  final Function(WorkoutRecord) onWorkoutFinished;
  const ActivitiesTab({super.key, required this.user, required this.onWorkoutFinished});
  
  @override
  State<ActivitiesTab> createState() => _ActivitiesTabState();
}

class _ActivitiesTabState extends State<ActivitiesTab> {
  String selectedSport = 'Alergare';
  
  // ==========================================
  // INCEPUT COD SPION ADĂUGAT
  // ==========================================
  StreamSubscription<DocumentSnapshot>? _watchSessionListener;
  bool _isWorkoutScreenOpen = false;

  @override
  void initState() {
    super.initState();
    _listenForWatchSession();
  }

 void _listenForWatchSession() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    _watchSessionListener = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('active_session')
        .doc('current')
        .snapshots()
        .listen((snap) {
      if (!snap.exists || !mounted) return;
      
      final data = snap.data() as Map<String, dynamic>;
      final isActive = data['isActive'] as bool? ?? false;
      final startedBy = data['startedBy'] as String? ?? '';
      final sport = data['sportName'] as String? ?? 'Alergare';

      // Reacționează DOAR la START. De STOP se va ocupa ecranul live!
      if (isActive && startedBy == 'watch' && !_isWorkoutScreenOpen) {
        _isWorkoutScreenOpen = true;
        setState(() => selectedSport = sport); 
        
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => LiveWorkoutScreen(
              user: widget.user, 
              sportName: sport, 
              onFinished: widget.onWorkoutFinished),
        )).then((_) {
          _isWorkoutScreenOpen = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _watchSessionListener?.cancel();
    super.dispose();
  }
  // ==========================================
  // SFÂRȘIT COD SPION ADĂUGAT
  // ==========================================

  final List<Map<String, dynamic>> sportsList = [
    {'name': 'Alergare', 'icon': Icons.directions_run},
    {'name': 'Ciclism', 'icon': Icons.directions_bike},
    {'name': 'Înot', 'icon': Icons.pool},
    {'name': 'Forță', 'icon': Icons.fitness_center},
    {'name': 'Yoga', 'icon': Icons.self_improvement},
    {'name': 'Tenis', 'icon': Icons.sports_tennis},
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Presupunând că buildAppHeader este definit altundeva în acest fișier sau mixin.
              // Dacă îți dă eroare la buildAppHeader, adaugă înapoi funcția pe care probabil o aveai mai jos.
              buildAppHeader(context),
              const SizedBox(height: 30),
              Text('Alege sportul pentru monitorizare', 
                  style: TextStyle(color: AppColors.textMain(context), fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15, childAspectRatio: 1.5),
                itemCount: sportsList.length,
                itemBuilder: (ctx, i) {
                  final sport = sportsList[i];
                  final isSel = selectedSport == sport['name'];
                  return GestureDetector(
                    onTap: () => setState(() => selectedSport = sport['name'] as String),
                    child: Container(
                      decoration: ShapeDecoration(
                        color: isSel ? AppColors.neonGreen.withValues(alpha: 0.15) : AppColors.cardBg(ctx),
                        shape: BeveledRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                            side: BorderSide(color: isSel ? AppColors.neonGreen : AppColors.border(ctx), width: 2)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(sport['icon'] as IconData, color: isSel ? AppColors.neonGreen : AppColors.textSub(ctx), size: 36),
                          const SizedBox(height: 8),
                          Text(sport['name'] as String,
                              style: TextStyle(color: isSel ? AppColors.textMain(ctx) : AppColors.textSub(ctx), fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  );
                },
              ),
              
              const SizedBox(height: 40), 
              
              GestureDetector(
                onTap: () async {
                  final uid = FirebaseAuth.instance.currentUser?.uid;
                  if (uid != null) {
                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(uid)
                        .collection('active_session')
                        .doc('current')
                        .set({
                      'isActive': true,
                      'startedBy': 'phone',
                      'sportName': selectedSport,
                    }, SetOptions(merge: true));
                  }

                  if (!context.mounted) return;
                  // Setăm flag-ul ca să știe spionul că ecranul e deschis
                  _isWorkoutScreenOpen = true; 
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => LiveWorkoutScreen(
                        user: widget.user,
                        sportName: selectedSport,
                        onFinished: widget.onWorkoutFinished),
                  )).then((_) {
                    // Când revenim pe ecranul de sporturi, resetăm flag-ul
                    _isWorkoutScreenOpen = false;
                  });
                },
                child: Container(
                  width: double.infinity,
                  height: 60,
                  decoration: ShapeDecoration(
                    color: AppColors.circleBg(context),
                    shape: BeveledRectangleBorder(
                        borderRadius: BorderRadius.circular(15), side: BorderSide(color: AppColors.neonGreen, width: 2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.play_arrow, color: AppColors.neonGreen),
                      const SizedBox(width: 10),
                      Text('START ${selectedSport.toUpperCase()}',
                          style: TextStyle(color: AppColors.neonGreen, fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // Dacă aveai funcția buildAppHeader în interiorul acestei clase, asigură-te că o păstrezi aici, jos.
  Widget buildAppHeader(BuildContext context) {
    // Am pus un placeholder aici, folosește codul tău real pentru buildAppHeader.
    return const SizedBox.shrink(); 
  }
}