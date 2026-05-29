import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/app_theme.dart';
import '../core/app_models.dart';
import '../tabs/dashboard_tab.dart';
import '../tabs/activities_tab.dart';
import '../tabs/evolution_tab.dart';
import '../tabs/profile_tab.dart';

class MainScreen extends StatefulWidget {
  final UserData initialUser;
  const MainScreen({super.key, required this.initialUser});
  
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  late UserData currentUser;
  List<WorkoutRecord> workoutHistory = [];

  @override
  void initState() {
    super.initState();
    currentUser = widget.initialUser;
  }

  void _addWorkout(WorkoutRecord r) => setState(() => workoutHistory.insert(0, r));
  void _jumpToActivities() => setState(() => _currentIndex = 1);

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardTab(user: currentUser, onStartPressed: _jumpToActivities),
      ActivitiesTab(user: currentUser, onWorkoutFinished: _addWorkout),
      EvolutionTab(history: workoutHistory, cronoAge: currentUser.age),
      ProfileTab(user: currentUser, onEditPressed: () => _showEditModal(context)),
    ];

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: screens[_currentIndex],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.neonGreen.withValues(alpha: 0.2), width: 1)),
          boxShadow: [BoxShadow(color: AppColors.neonGreen.withValues(alpha: 0.05), blurRadius: 20)],
        ),
        child: BottomNavigationBar(
          backgroundColor: AppColors.navBar(context),
          type: BottomNavigationBarType.fixed,
          selectedItemColor: AppColors.neonGreen,
          unselectedItemColor: AppColors.textMuted(context),
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
            BottomNavigationBarItem(icon: Icon(Icons.bolt), label: 'Activități'),
            BottomNavigationBarItem(icon: Icon(Icons.auto_graph), label: 'Evoluție'),
            BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Profil'),
          ],
        ),
      ),
    );
  }

  void _showEditModal(BuildContext context) {
    final nameCtrl = TextEditingController(text: currentUser.name);
    final ageCtrl = TextEditingController(text: currentUser.age.toString());
    final weightCtrl = TextEditingController(text: currentUser.weight.toString());
    final heightCtrl = TextEditingController(text: currentUser.height.toString());
    final hrCtrl = TextEditingController(text: currentUser.restingHr.toString());
    final sleepCtrl = TextEditingController(text: currentUser.sleepDuration.toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 24, right: 24, top: 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Editează Profilul', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textMain(ctx))),
              const SizedBox(height: 20),
              _modalField('Nume complet', nameCtrl, TextInputType.name, ctx),
              Row(children: [
                Expanded(child: _modalField('Vârstă (ani)', ageCtrl, TextInputType.number, ctx)),
                const SizedBox(width: 15),
                Expanded(child: _modalField('Greutate (kg)', weightCtrl, TextInputType.number, ctx)),
              ]),
              Row(children: [
                Expanded(child: _modalField('Înălțime (cm)', heightCtrl, TextInputType.number, ctx)),
                const SizedBox(width: 15),
                Expanded(child: _modalField('Puls Repaus', hrCtrl, TextInputType.number, ctx)),
              ]),
              _modalField('Somn (ore)', sleepCtrl, const TextInputType.numberWithOptions(decimal: true), ctx),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.neonBlue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25))),
                  onPressed: () async {
                    final updated = UserData(
                      name: nameCtrl.text,
                      age: int.tryParse(ageCtrl.text) ?? currentUser.age,
                      weight: int.tryParse(weightCtrl.text) ?? currentUser.weight,
                      height: int.tryParse(heightCtrl.text) ?? currentUser.height,
                      restingHr: int.tryParse(hrCtrl.text) ?? currentUser.restingHr,
                      sleepDuration: double.tryParse(sleepCtrl.text) ?? currentUser.sleepDuration,
                      dailySteps: currentUser.dailySteps,
                    );
                    setState(() => currentUser = updated);
                    final uid = FirebaseAuth.instance.currentUser?.uid;
                    if (uid != null) {
                      await FirebaseFirestore.instance.collection('users').doc(uid).update({
                        'name': updated.name,
                        'age': updated.age,
                        'weight': updated.weight,
                        'height': updated.height,
                        'restingHr': updated.restingHr,
                        'sleepDuration': updated.sleepDuration,
                      });
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('SALVEAZĂ MODIFICĂRILE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modalField(String label, TextEditingController ctrl, TextInputType type, BuildContext ctx) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextField(
        controller: ctrl,
        keyboardType: type,
        style: TextStyle(color: AppColors.textMain(ctx)),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: AppColors.textSub(ctx)),
          filled: true,
          fillColor: AppColors.circleBg(ctx),
          enabledBorder: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.circular(15)),
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppColors.neonBlue), borderRadius: BorderRadius.circular(15)),
        ),
      ),
    );
  }
}