import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/app_theme.dart';
import '../core/app_models.dart';

// ==========================================
// ECRAN ANTRENAMENT LIVE
// ==========================================
class LiveWorkoutScreen extends StatefulWidget {
  final UserData user;
  final String sportName;
  final Function(WorkoutRecord) onFinished;

  const LiveWorkoutScreen({super.key, required this.user, required this.sportName, required this.onFinished});

  @override
  State<LiveWorkoutScreen> createState() => _LiveWorkoutScreenState();
}

class _LiveWorkoutScreenState extends State<LiveWorkoutScreen> {
  int durationSeconds = 0;
  int currentHr = 75;
  late Timer _workoutTimer;
  late Timer _hrTimer;
  bool _hasAlertedHr = false;

  StreamSubscription<StepCount>? _stepStream;
  int _steps = 0;
  int? _initialSteps;
  String _pedometerStatus = 'Inițializare senzor...';

  // NOU: Listener pentru sesiunea activă de pe ceas (ceasul = master)
  StreamSubscription<DocumentSnapshot>? _watchSessionListener;
  bool _sessionStartedFromWatch = false;
  String? _activeSessionId;

  @override
  void initState() {
    super.initState();
    
    _startTimers();
    if (widget.sportName == 'Alergare') _initPedometer();
    _publishSessionToFirestore(); // Anunță ceasul că s-a pornit sesiunea de pe telefon
    _listenToWatchSession();  
  }

  // ==========================================
  // FUNCȚIA DE OPRIRE (Corect poziționată acum)
  // ==========================================
  void _endSession() async {
    if (!mounted) return;
    
    // 1. Spunem ceasului să se oprească politicos, FĂRĂ să distrugem baza de date
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('active_session')
          .doc('current')
          .set({'isActive': false}, SetOptions(merge: true)); // Asta rezolvă comunicarea!
    }

    final bioAge = KaggleBioAgePredictor.calculateBioAge(widget.user, workoutAvgHr: currentHr);
    final kcal = KaggleBioAgePredictor.calculateCalories(currentHr, widget.user.weight, widget.user.age, durationSeconds);
    final distKm = KaggleBioAgePredictor.calculateDistanceKm(_steps);
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutSummaryScreen(
          user: widget.user,
          sportName: widget.sportName,
          durationSeconds: durationSeconds,
          avgHr: currentHr,
          bioAgeResult: bioAge,
          caloriesBurned: kcal,
          distanceKm: distKm,
          steps: _steps,
        ),
      ),
    );
  }

  // ==========================================
  // NOU: Publică sesiunea activă în Firestore
  // ca ceasul să știe că telefonul a pornit
  // ==========================================
  Future<void> _publishSessionToFirestore() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('active_session')
          .doc('current')
          .set({
        'isActive': true,
        'sportName': widget.sportName,
        'startedBy': 'phone',
        'startedAt': Timestamp.now(),
        'hr': 0,
        'steps': 0,
      });
    } catch (_) {}
  }

  // ==========================================
  // NOU: Ascultă datele live de pe ceas
  // Dacă ceasul trimite hr și pași, îi preluăm
  // ==========================================
 void _listenToWatchSession() {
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

      // VERIFICĂM OPRIREA DE PE CEAS
      final isActive = data['isActive'] as bool? ?? true;
      if (!isActive) {
        _endSession(); // Acum știe exact ce să facă!
        return; 
      }

      final watchHr = data['hr'] as int? ?? 0;
      final watchSteps = data['steps'] as int? ?? 0;
      final startedBy = data['startedBy'] as String? ?? 'phone';

      if (startedBy == 'watch' && !_sessionStartedFromWatch) {
        setState(() => _sessionStartedFromWatch = true);
      }

      if (watchHr > 30 && watchHr < 220 && mounted) {
        setState(() => currentHr = watchHr);
      }

      if (watchSteps > 0 && mounted) {
        setState(() => _steps = watchSteps);
      }
    });
  }

  Future<void> _initPedometer() async {
    setState(() => _pedometerStatus = 'Verific permisiuni...');
    bool granted = await Permission.activityRecognition.isGranted;
    if (!granted) granted = (await Permission.activityRecognition.request()).isGranted;
    setState(() => _pedometerStatus = 'Conectat. Aștept primul pas...');
    _stepStream = Pedometer.stepCountStream.listen((e) {
      if (!mounted) return;
      // Folosim pedometrul telefonului doar dacă ceasul nu trimite date
      if (!_sessionStartedFromWatch) {
        setState(() {
          _pedometerStatus = 'Senzor Activ (Raw: ${e.steps})';
          _initialSteps ??= e.steps;
          _steps = e.steps - _initialSteps!;
        });
      }
    }, onError: (_) {
      if (mounted) setState(() => _pedometerStatus = 'Eroare Senzor');
    });
  }

  void _startTimers() {
    _workoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => durationSeconds++);
    });
    // Simulăm HR doar dacă ceasul nu trimite date reale
    _hrTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      if (!_sessionStartedFromWatch) {
        setState(() {
          currentHr = 80 + Random().nextInt(40);
          if (currentHr > 115 && !_hasAlertedHr) {
            _hasAlertedHr = true;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Puls ridicat detectat!', style: TextStyle(color: Colors.white)),
                backgroundColor: Colors.orangeAccent,
              ),
            );
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _workoutTimer.cancel();
    _hrTimer.cancel();
    _stepStream?.cancel();
    _watchSessionListener?.cancel();
    _clearActiveSession();
    super.dispose();
  }

  // Curăță sesiunea activă din Firestore când ieșim
  Future<void> _clearActiveSession() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('active_session')
          .doc('current')
          .set({'isActive': false}, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _callEmergency() async {
    final uri = Uri(scheme: 'tel', path: '+407xxxxxxxx');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _triggerFall() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const FallAlertDialog(),
    );
    if (!mounted) return;
    if (result == true) _callEmergency();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 30.0, horizontal: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Indicator dacă datele vin de pe ceas
              if (_sessionStartedFromWatch)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.neonGreen.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.neonGreen.withValues(alpha: 0.5)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.watch, color: AppColors.neonGreen, size: 14),
                    const SizedBox(width: 6),
                    Text('Date live de pe ceas', style: TextStyle(color: AppColors.neonGreen, fontSize: 11, fontWeight: FontWeight.bold)),
                  ]),
                ),

              const SizedBox(height: 20),
              Text('MONITORIZARE: ${widget.sportName.toUpperCase()}',
                  style: TextStyle(color: AppColors.textSub(context), fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 2)),
              const SizedBox(height: 40),
              Icon(Icons.favorite, color: AppColors.neonRed, size: 80),
              const SizedBox(height: 10),
              Text('$currentHr',
                  style: TextStyle(fontSize: 70, fontWeight: FontWeight.w900, color: AppColors.textMain(context), height: 1.0)),
              Text('bpm', style: TextStyle(fontSize: 20, color: AppColors.textMedium(context))),
              const SizedBox(height: 30),

              if (widget.sportName == 'Alergare') ...[
                Icon(Icons.directions_run, color: AppColors.neonBlue, size: 40),
                const SizedBox(height: 10),
                Text('$_steps',
                    style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: AppColors.neonBlue, height: 1.0)),
                Text('Pași', style: TextStyle(fontSize: 16, color: AppColors.textMedium(context))),
                const SizedBox(height: 5),
                if (!_sessionStartedFromWatch)
                  Text(_pedometerStatus,
                      style: const TextStyle(fontSize: 10, color: Colors.yellowAccent, fontStyle: FontStyle.italic)),
                const SizedBox(height: 30),
              ],

              Text('${durationSeconds ~/ 60}m ${durationSeconds % 60}s',
                  style: TextStyle(fontSize: 30, color: AppColors.textMain(context), fontWeight: FontWeight.bold)),

              const SizedBox(height: 50),

              GestureDetector(
                onLongPress: _triggerFall,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: ShapeDecoration(
                    shape: BeveledRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: BorderSide(color: Colors.orangeAccent.withValues(alpha: 0.5))),
                  ),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
                    SizedBox(width: 10),
                    Text('SIMULARE CĂZĂTURĂ', style: TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),

              const SizedBox(height: 30),
              Text('ȚINE APĂSAT PE BUTONUL DE JOS PENTRU A OPRI',
                  style: TextStyle(color: AppColors.textMuted(context), fontSize: 10, letterSpacing: 1)),
              const SizedBox(height: 15),

                GestureDetector(
                  onLongPress: _endSession,
                  
                  child: Container(
                    width: 80, height: 80,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.neonRed, width: 2)),
                    child: Icon(Icons.stop_rounded, color: AppColors.neonRed, size: 40),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// DIALOG CĂZĂTURĂ — păstrat identic
// ==========================================
class FallAlertDialog extends StatefulWidget {
  const FallAlertDialog({super.key});
  @override
  State<FallAlertDialog> createState() => _FallAlertDialogState();
}

class _FallAlertDialogState extends State<FallAlertDialog> {
  int countdown = 15;
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (countdown > 0) {
        setState(() => countdown--);
      } else {
        t.cancel();
        Navigator.pop(context, true);
      }
    });
  }

  @override
  void dispose() { _timer.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBg(context),
      shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(15), side: BorderSide(color: AppColors.neonRed, width: 2)),
      title: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.personal_injury, color: AppColors.neonRed, size: 26),
        const SizedBox(width: 8),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('CĂZĂTURĂ DETECTATĂ!',
                style: TextStyle(color: AppColors.neonRed, fontWeight: FontWeight.bold, fontSize: 18)),
          ),
        ),
      ]),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
        Text('Senzorii au înregistrat un impact puternic.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMedium(context), fontSize: 14)),
        const SizedBox(height: 20),
        Text('Apelare servicii de urgență în:', style: TextStyle(color: AppColors.textMain(context), fontSize: 16)),
        const SizedBox(height: 10),
        Text('$countdown s',
            style: TextStyle(color: AppColors.neonRed, fontSize: 50, fontWeight: FontWeight.w900)),
      ]),
      actionsAlignment: MainAxisAlignment.spaceEvenly,
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.neonGreen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          onPressed: () { _timer.cancel(); Navigator.pop(context, false); },
          child: const Text('SUNT BINE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.neonRed, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          onPressed: () { _timer.cancel(); Navigator.pop(context, true); },
          child: const Text('SUNĂ ACUM', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}

// ==========================================
// ECRAN SUMAR ANTRENAMENT — cu toate datele noi
// ==========================================
class WorkoutSummaryScreen extends StatelessWidget {
  final UserData user;
  final String sportName;
  final int durationSeconds;
  final int avgHr;
  final int bioAgeResult;
  final int caloriesBurned;
  final double distanceKm;
  final int steps;

  const WorkoutSummaryScreen({
    super.key,
    required this.user,
    required this.sportName,
    required this.durationSeconds,
    required this.avgHr,
    required this.bioAgeResult,
    required this.caloriesBurned,
    this.distanceKm = 0.0,
    this.steps = 0,
  });

  Future<void> _saveToFirestore() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('workouts')
        .add({
      'sportName': sportName,
      'durationSeconds': durationSeconds,
      'avgHr': avgHr,
      'bioAgeResult': bioAgeResult,
      'caloriesBurned': caloriesBurned,
      'distanceKm': double.parse(distanceKm.toStringAsFixed(2)),
      'steps': steps,
      'date': Timestamp.now(), // Data + ora salvate automat
      'source': 'phone',
    });
  }

  @override
  Widget build(BuildContext context) {
    final isGood = bioAgeResult <= user.age;
    final color = isGood ? AppColors.neonGreen : Colors.orangeAccent;

    // Generăm sfaturile personalizate
    final sfaturi = KaggleBioAgePredictor.generatePostWorkoutAdvice(
      user,
      avgHr: avgHr,
      durationSeconds: durationSeconds,
      bioAgeResult: bioAgeResult,
      caloriesBurned: caloriesBurned,
    );

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text('ANALIZĂ KAGGLE: ${sportName.toUpperCase()}',
                    style: TextStyle(color: AppColors.textSub(context), fontSize: 14, letterSpacing: 1.5, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 20),

              // Card principal Bio-Age
              Center(
                child: Container(
                  padding: const EdgeInsets.all(25),
                  decoration: ShapeDecoration(
                    color: color.withValues(alpha: 0.1),
                    shape: BeveledRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: color.withValues(alpha: 0.5), width: 2)),
                  ),
                  child: Column(children: [
                    Text('VÂRSTĂ BIOLOGICĂ EVALUATĂ',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text('$bioAgeResult',
                        style: TextStyle(fontSize: 75, fontWeight: FontWeight.w900, color: AppColors.textMain(context), height: 1.0)),
                    Text('ANI', style: TextStyle(fontSize: 18, color: AppColors.textMain(context), fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(height: 25),

              // ==========================================
              // NOU: Grid cu toate statisticile sesiunii
              // ==========================================
              Container(
                padding: const EdgeInsets.all(16),
                decoration: ShapeDecoration(
                  color: AppColors.cardBg(context),
                  shape: BeveledRectangleBorder(
                      borderRadius: BorderRadius.circular(15), side: BorderSide(color: AppColors.border(context))),
                ),
                child: Column(
                  children: [
                    Text('STATISTICI SESIUNE', style: TextStyle(color: AppColors.textMuted(context), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)),
                    const SizedBox(height: 15),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _statItem(Icons.timer, 'Durată', '${durationSeconds ~/ 60}m ${durationSeconds % 60}s', AppColors.neonBlue, context),
                        _statItem(Icons.favorite, 'Puls Mediu', '$avgHr bpm', AppColors.neonRed, context),
                        _statItem(Icons.local_fire_department, 'Calorii', '$caloriesBurned kcal', Colors.orangeAccent, context),
                      ],
                    ),
                    const SizedBox(height: 15),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _statItem(Icons.route, 'Distanță', '${distanceKm.toStringAsFixed(2)} km', AppColors.neonGreen, context),
                        _statItem(Icons.directions_run, 'Pași', '$steps', AppColors.neonPurple, context),
                        _statItem(Icons.monitor_heart, 'Bio-Age', '$bioAgeResult ani', color, context),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),

              // ==========================================
              // NOU: Sfaturi personalizate post-antrenament
              // ==========================================
              Text('💡 SFATURI PERSONALIZATE',
                  style: TextStyle(color: AppColors.textMain(context), fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...sfaturi.map((sfat) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Text(sfat, style: TextStyle(color: AppColors.textMedium(context), fontSize: 13, height: 1.4)),
              )),
              const SizedBox(height: 25),

              // Buton salvare
              SizedBox(
                width: double.infinity, height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.circleBg(context),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30), side: BorderSide(color: AppColors.neonGreen)),
                  ),
                  onPressed: () async {
                    await _saveToFirestore();
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: Text('SALVEAZĂ ÎN CLOUD ȘI ÎNCHIDE',
                      style: TextStyle(color: AppColors.neonGreen, fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statItem(IconData icon, String label, String value, Color color, BuildContext ctx) {
    return Column(children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(height: 4),
      Text(value, style: TextStyle(color: AppColors.textMain(ctx), fontSize: 13, fontWeight: FontWeight.bold)),
      Text(label, style: TextStyle(color: AppColors.textMuted(ctx), fontSize: 10)),
    ]);
  }
}