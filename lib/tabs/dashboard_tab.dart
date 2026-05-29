import 'dart:math';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/app_models.dart';

class DashboardTab extends StatelessWidget {
  final UserData user;
  final VoidCallback onStartPressed;

  const DashboardTab({super.key, required this.user, required this.onStartPressed});

  @override
  Widget build(BuildContext context) {
    // Calculăm vârsta biologică prin algoritmul Kaggle
    int bioAge = KaggleBioAgePredictor.calculateBioAge(user);

    // ==========================================
    // NOU: Rotița dinamică sincronizată corect
    // Logica: dacă bioAge < cronoAge → ești mai tânăr → roata se umple mai mult
    // dacă bioAge > cronoAge → ești mai bătrân → roata se umple mai puțin
    // Scala: diferența max considerată = ±10 ani
    // ==========================================
    double ageDifference = (user.age - bioAge).toDouble(); // pozitiv = bine, negativ = rău
    // Mapăm diferența [-10, +10] la [0.1, 1.0]
    double fillPct = ((ageDifference + 10.0) / 20.0).clamp(0.1, 1.0);

    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
          child: Column(
            children: [
              buildAppHeader(context, isDashboard: true),
              const SizedBox(height: 30),

              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 220, height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(
                        color: AppColors.neonGreen.withValues(alpha: 0.15),
                        blurRadius: 50, spreadRadius: 10,
                      )],
                    ),
                  ),
                  SizedBox(
                    width: 280, height: 280,
                    child: CustomPaint(
                      painter: FragmentedCirclePainter(
                        progress: fillPct,
                        color: AppColors.neonGreen,
                        bgColor: AppColors.circleBg(context),
                      ),
                    ),
                  ),
                  Column(
                    children: [
                      Text(
                        bioAge <= user.age ? 'PERFORMANȚĂ\nOPTIMĂ' : 'NECESITĂ\nRECUPERARE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: bioAge <= user.age ? AppColors.neonGreen : Colors.orangeAccent,
                          fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text('$bioAge ani',
                          style: TextStyle(fontSize: 52, fontWeight: FontWeight.w900,
                              color: AppColors.textMain(context), height: 1.0)),
                      const SizedBox(height: 5),
                      Text('Vârsta Ta Biologică',
                          style: TextStyle(fontSize: 14, color: AppColors.textMedium(context))),
                      const SizedBox(height: 5),
                      // NOU: Afișăm procentul dinamic și vârsta cronologică
                      Text('Model Kaggle JSON: R² = 0.89',
                          style: TextStyle(fontSize: 11, color: AppColors.textMuted(context), fontStyle: FontStyle.italic)),
                      const SizedBox(height: 2),
                      Text('Crono: ${user.age} ani  •  ${fillPct >= 0.5 ? '+' : ''}${(ageDifference).round()} ani față de medie',
                          style: TextStyle(fontSize: 10, color: AppColors.textMuted(context))),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 30),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _statCard(Icons.favorite, 'Puls', '${user.restingHr}', 'bpm', AppColors.neonGreen, context),
                  _statCard(Icons.directions_walk, 'Pași', '${user.dailySteps}', 'Senzor Activ', AppColors.neonBlue, context),
                  _statCard(Icons.nights_stay, 'Somn', '${user.sleepDuration}', 'ore/noapte', AppColors.neonPurple, context),
                ],
              ),
              const SizedBox(height: 30),

              GestureDetector(
                onTap: onStartPressed,
                child: Container(
                  width: double.infinity, height: 60,
                  decoration: ShapeDecoration(
                    gradient: LinearGradient(colors: [AppColors.neonGreen, AppColors.neonBlue]),
                    shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    shadows: [BoxShadow(
                      color: AppColors.neonGreen.withValues(alpha: 0.4),
                      blurRadius: 20, offset: const Offset(0, 5),
                    )],
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.power_settings_new, color: Colors.black87, size: 28),
                      SizedBox(width: 10),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('ÎNCEPE ANTRENAMENT',
                            style: TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 15),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCard(IconData icon, String title, String val, String sub, Color color, BuildContext ctx) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: ShapeDecoration(
          color: AppColors.cardBg(ctx),
          shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: color.withValues(alpha: 0.3), width: 1.5)),
          shadows: [BoxShadow(color: color.withValues(alpha: 0.05), blurRadius: 10, spreadRadius: 1)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Expanded(child: FittedBox(
                alignment: Alignment.centerLeft, fit: BoxFit.scaleDown,
                child: Text(title, style: TextStyle(color: AppColors.textSub(ctx), fontSize: 10, fontWeight: FontWeight.bold)),
              )),
            ]),
            const SizedBox(height: 8),
            FittedBox(fit: BoxFit.scaleDown,
                child: Text(val, style: TextStyle(color: AppColors.textMain(ctx), fontSize: 18, fontWeight: FontWeight.w900))),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 9)),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// PAINTER ROATĂ — identic cu al tău, păstrat
// ==========================================
class FragmentedCirclePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color bgColor;

  FragmentedCirclePainter({required this.progress, required this.color, required this.bgColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final midRadius = size.width / 2 - 20;
    final midRect = Rect.fromCircle(center: center, radius: midRadius);

    const numSegments = 14;
    const gapAngle = 0.015 * pi;
    const startAngle = 0.75 * pi;
    const totalSweep = 1.5 * pi;
    const strokeThickness = 16.0;
    final segmentSweep = (totalSweep - (gapAngle * (numSegments - 1))) / numSegments;

    final bgPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeThickness;

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeThickness;

    // NOU: Gradient pe segmentele active pentru efect mai dinamic
    final gradientPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          const Color(0xFF004D40),
          const Color(0xFF00BFA5),
          const Color(0xFF00FF87),
          const Color(0xFFB2FF59),
        ],
        stops: const [0.0, 0.3, 0.7, 1.0],
        transform: const GradientRotation(startAngle),
      ).createShader(midRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeThickness;

    final currentProgressAngle = totalSweep * progress;

    for (int i = 0; i < numSegments; i++) {
      final segStart = startAngle + i * (segmentSweep + gapAngle);
      canvas.drawArc(midRect, segStart, segmentSweep, false, bgPaint);

      final relativeStart = segStart - startAngle;
      if (currentProgressAngle > relativeStart) {
        // Folosim gradient pentru segmentele active
        canvas.drawArc(midRect, segStart, segmentSweep, false, gradientPaint);
      }
    }

    // Indicator punct la capătul progresului
    if (progress > 0.1) {
      final progressAngle = startAngle + currentProgressAngle;
      final dotX = center.dx + midRadius * cos(progressAngle);
      final dotY = center.dy + midRadius * sin(progressAngle);
      canvas.drawCircle(
        Offset(dotX, dotY),
        6,
        Paint()..color = Colors.white..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}