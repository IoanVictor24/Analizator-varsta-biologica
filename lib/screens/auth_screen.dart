import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/app_theme.dart';
import '../core/app_models.dart';
import 'main_screen.dart'; // Va da o mică eroare până creăm MainScreen, e normal!

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  bool isLoading = false;
  bool _isPasswordVisible = false;
  
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg, style: const TextStyle(color: Colors.white)), backgroundColor: AppColors.neonRed),
    );
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg, style: const TextStyle(color: Colors.black)), backgroundColor: AppColors.neonGreen),
    );
  }

  Future<void> _authenticate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => isLoading = true);

    final email = _emailCtrl.text.trim().toLowerCase();
    final password = _passCtrl.text;

    try {
      if (isLogin) {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
        final doc = await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).get();

        if (doc.exists && mounted) {
          final data = doc.data() as Map<String, dynamic>;
          final user = UserData(
            name: data['name'] ?? 'Utilizator',
            age: (data['age'] ?? 25) as int,
            weight: (data['weight'] ?? 70) as int,
            height: (data['height'] ?? 175) as int,
            restingHr: (data['restingHr'] ?? 65) as int,
            sleepDuration: (data['sleepDuration'] ?? 8.0).toDouble(),
            dailySteps: (data['dailySteps'] ?? 0) as int,
          );
          _showSuccess('Autentificare reușită!');
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MainScreen(initialUser: user)));
        } else {
          _showError('Datele utilizatorului nu au fost găsite.');
        }
      } else {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
        final newUser = UserData(
          name: _nameCtrl.text.trim(),
          age: int.parse(_ageCtrl.text),
          weight: int.parse(_weightCtrl.text),
          height: int.parse(_heightCtrl.text),
          restingHr: 65,
          sleepDuration: 8.0,
          dailySteps: 0,
        );
        await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
          'name': newUser.name,
          'age': newUser.age,
          'weight': newUser.weight,
          'height': newUser.height,
          'restingHr': newUser.restingHr,
          'sleepDuration': newUser.sleepDuration,
          'dailySteps': newUser.dailySteps,
        });
        if (mounted) {
          _showSuccess('Cont creat cu succes!');
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MainScreen(initialUser: newUser)));
        }
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
        _showError('Email sau parolă incorectă.');
      } else if (e.code == 'email-already-in-use') {
        _showError('Acest email este deja folosit!');
      } else if (e.code == 'weak-password') {
        _showError('Parola este prea slabă (minim 6 caractere).');
      } else {
        _showError('Eroare: ${e.message}');
      }
    } catch (e) {
      if (mounted) _showError('Eroare ascunsă: $e');
    }
    if (mounted) setState(() => isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.neonGreen, width: 2),
                      boxShadow: [BoxShadow(color: AppColors.neonGreen.withValues(alpha: 0.2), blurRadius: 30)],
                    ),
                    child: Icon(Icons.monitor_heart, size: 60, color: AppColors.neonGreen),
                  ),
                  const SizedBox(height: 20),
                  Text('BIOCYCLE', style: TextStyle(color: AppColors.textMain(context), fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 3)),
                  Text(isLogin ? 'Autentificare Cloud' : 'Înregistrare în Cloud', style: TextStyle(color: AppColors.textSub(context), fontSize: 14)),
                  const SizedBox(height: 40),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: ShapeDecoration(
                      color: AppColors.cardBg(context),
                      shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: AppColors.border(context))),
                    ),
                    child: Column(
                      children: [
                        if (!isLogin) ...[
                          _field('Nume Complet', Icons.person, _nameCtrl, validator: (v) => v!.isEmpty ? 'Obligatoriu' : null),
                          Row(children: [
                            Expanded(child: _field('Vârstă', Icons.cake, _ageCtrl, isNumber: true, validator: (v) => v!.isEmpty ? 'X' : null)),
                            const SizedBox(width: 10),
                            Expanded(child: _field('Kg', Icons.monitor_weight, _weightCtrl, isNumber: true, validator: (v) => v!.isEmpty ? 'X' : null)),
                            const SizedBox(width: 10),
                            Expanded(child: _field('Cm', Icons.height, _heightCtrl, isNumber: true, validator: (v) => v!.isEmpty ? 'X' : null)),
                          ]),
                        ],
                        _field('Email', Icons.email, _emailCtrl, validator: (v) {
                          if (v!.isEmpty) return 'Introduceți email-ul';
                          if (!v.contains('@')) return 'Email invalid';
                          return null;
                        }),
                        _field('Parolă', Icons.lock, _passCtrl, isPassword: true, validator: (v) {
                          if (v!.isEmpty) return 'Introduceți parola';
                          if (v.length < 6) return 'Minim 6 caractere';
                          return null;
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  isLoading
                      ? CircularProgressIndicator(color: AppColors.neonGreen)
                      : SizedBox(
                          width: double.infinity,
                          height: 60,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.neonGreen,
                              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: _authenticate,
                            child: Text(
                              isLogin ? 'CONECTARE' : 'CREEAZĂ CONT',
                              style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                            ),
                          ),
                        ),
                  const SizedBox(height: 20),
                  TextButton(
                    onPressed: () {
                      _formKey.currentState?.reset();
                      setState(() { isLogin = !isLogin; _isPasswordVisible = false; });
                    },
                    child: Text(
                      isLogin ? 'Nu ai cont? Înregistrează-te aici.' : 'Ai deja cont? Conectează-te.',
                      style: TextStyle(color: AppColors.neonBlue, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(String hint, IconData icon, TextEditingController ctrl,
      {bool isPassword = false, bool isNumber = false, String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: ctrl,
        obscureText: isPassword ? !_isPasswordVisible : false,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        style: TextStyle(color: AppColors.textMain(context)),
        validator: validator,
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: AppColors.textSub(context), size: 20),
          suffixIcon: isPassword
              ? IconButton(
                  icon: Icon(_isPasswordVisible ? Icons.visibility : Icons.visibility_off, color: AppColors.textSub(context), size: 20),
                  onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                )
              : null,
          hintText: hint,
          hintStyle: TextStyle(color: AppColors.textMuted(context)),
          filled: true,
          fillColor: AppColors.circleBg(context),
          enabledBorder: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppColors.neonGreen), borderRadius: BorderRadius.circular(10)),
          errorBorder: OutlineInputBorder(borderSide: BorderSide(color: AppColors.neonRed), borderRadius: BorderRadius.circular(10)),
          focusedErrorBorder: OutlineInputBorder(borderSide: BorderSide(color: AppColors.neonRed), borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}