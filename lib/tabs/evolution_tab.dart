import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import '../core/app_theme.dart';
import '../core/app_models.dart';

class EvolutionTab extends StatefulWidget {
  final List<WorkoutRecord> history;
  final int cronoAge;

  const EvolutionTab({super.key, required this.history, required this.cronoAge});

  @override
  State<EvolutionTab> createState() => _EvolutionTabState();
}

class _EvolutionTabState extends State<EvolutionTab> {
  int _activeChart = 0;
  List<Map<String, dynamic>> _workouts = [];
  bool _isLoading = true;
  // NOU: card expandat pentru detalii sesiune
  int? _expandedIndex;

  @override
  void initState() {
    super.initState();
    _loadFromFirestore();
  }

  Future<void> _loadFromFirestore() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('workouts')
          .orderBy('date', descending: false)
          .limitToLast(10)
          .get();
      if (!mounted) return;
      setState(() {
        _workouts = snap.docs.map((d) => d.data()).toList();
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<FlSpot> _bioAgeSpots() {
    if (_workouts.isEmpty) {
      return [
        FlSpot(1, widget.cronoAge + 1.0), FlSpot(2, widget.cronoAge - 1.0),
        FlSpot(3, widget.cronoAge.toDouble()), FlSpot(4, widget.cronoAge - 2.0),
      ];
    }
    return List.generate(_workouts.length, (i) =>
        FlSpot((i + 1).toDouble(), ((_workouts[i]['bioAgeResult'] ?? widget.cronoAge) as num).toDouble()));
  }

  List<FlSpot> _hrSpots() {
    if (_workouts.isEmpty) {
      return [FlSpot(1, 95), FlSpot(2, 110), FlSpot(3, 102), FlSpot(4, 115)];
    }
    return List.generate(_workouts.length, (i) =>
        FlSpot((i + 1).toDouble(), ((_workouts[i]['avgHr'] ?? 100) as num).toDouble()));
  }

  @override
  Widget build(BuildContext context) {
    final isBio = _activeChart == 0;
    final chartColor = isBio ? AppColors.neonGreen : AppColors.neonRed;
    final spots = isBio ? _bioAgeSpots() : _hrSpots();
    final minY = isBio ? (widget.cronoAge - 10).toDouble() : 50.0;
    final maxY = isBio ? (widget.cronoAge + 5).toDouble() : 160.0;
    final yInterval = isBio ? 2.0 : 20.0;
    final refY = isBio ? widget.cronoAge.toDouble() : 120.0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildAppHeader(context),
            const SizedBox(height: 20),

            // Toggle grafice — identic cu al tău
            Row(children: [
              Expanded(child: GestureDetector(
                onTap: () => setState(() => _activeChart = 0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isBio ? AppColors.neonGreen.withValues(alpha: 0.15) : AppColors.cardBg(context),
                    borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), bottomLeft: Radius.circular(12)),
                    border: Border.all(color: isBio ? AppColors.neonGreen : AppColors.border(context), width: 1.5),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.analytics, color: isBio ? AppColors.neonGreen : AppColors.textSub(context), size: 16),
                    const SizedBox(width: 6),
                    Text('Vârstă Kaggle', style: TextStyle(
                        color: isBio ? AppColors.neonGreen : AppColors.textSub(context),
                        fontWeight: FontWeight.bold, fontSize: 13)),
                  ]),
                ),
              )),
              Expanded(child: GestureDetector(
                onTap: () => setState(() => _activeChart = 1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: !isBio ? AppColors.neonRed.withValues(alpha: 0.15) : AppColors.cardBg(context),
                    borderRadius: const BorderRadius.only(topRight: Radius.circular(12), bottomRight: Radius.circular(12)),
                    border: Border.all(color: !isBio ? AppColors.neonRed : AppColors.border(context), width: 1.5),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.favorite, color: !isBio ? AppColors.neonRed : AppColors.textSub(context), size: 16),
                    const SizedBox(width: 6),
                    Text('Evoluție Puls', style: TextStyle(
                        color: !isBio ? AppColors.neonRed : AppColors.textSub(context),
                        fontWeight: FontWeight.bold, fontSize: 13)),
                  ]),
                ),
              )),
            ]),
            const SizedBox(height: 15),

            // Grafic — identic cu al tău
            _isLoading
                ? SizedBox(height: 180, child: Center(child: CircularProgressIndicator(color: AppColors.neonGreen)))
                : Container(
                    height: 180,
                    padding: const EdgeInsets.only(right: 20, top: 15, bottom: 5),
                    decoration: ShapeDecoration(
                      color: AppColors.cardBg(context),
                      shape: BeveledRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                          side: BorderSide(color: chartColor.withValues(alpha: 0.3))),
                    ),
                    child: LineChart(
                      LineChartData(
                        gridData: FlGridData(
                          show: true, drawVerticalLine: false, horizontalInterval: yInterval,
                          getDrawingHorizontalLine: (v) =>
                              FlLine(color: AppColors.border(context).withValues(alpha: 0.3), strokeWidth: 1),
                        ),
                        titlesData: FlTitlesData(
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(sideTitles: SideTitles(
                            showTitles: true, reservedSize: 35, interval: yInterval,
                            getTitlesWidget: (v, m) => Text('${v.toInt()}',
                                style: TextStyle(color: AppColors.textSub(context), fontSize: 10, fontWeight: FontWeight.bold)),
                          )),
                        ),
                        borderData: FlBorderData(show: false),
                        minY: minY, maxY: maxY,
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots, isCurved: true, color: chartColor, barWidth: 3,
                            dotData: const FlDotData(show: true),
                            belowBarData: BarAreaData(show: true, color: chartColor.withValues(alpha: 0.08)),
                          ),
                          LineChartBarData(
                            spots: [FlSpot(0, refY), FlSpot((spots.length + 1).toDouble(), refY)],
                            isCurved: false, color: Colors.orangeAccent.withValues(alpha: 0.4),
                            barWidth: 1.5, dotData: const FlDotData(show: false), dashArray: [5, 5],
                          ),
                        ],
                      ),
                    ),
                  ),
            const SizedBox(height: 20),

            Text('Istoric Detaliat Sesiuni',
                style: TextStyle(color: AppColors.textMain(context), fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),

            // ==========================================
            // NOU: Istoric detaliat cu card expandabil
            // ==========================================
            Expanded(
              child: _workouts.isEmpty && widget.history.isEmpty
                  ? Center(child: Text('Nu există antrenamente.', style: TextStyle(color: AppColors.textSub(context))))
                  : RefreshIndicator(
                      onRefresh: _loadFromFirestore,
                      color: AppColors.neonGreen,
                      child: ListView.builder(
                        itemCount: _workouts.isNotEmpty ? _workouts.length : widget.history.length,
                        itemBuilder: (ctx, index) {
                          final data = _workouts.isNotEmpty ? _workouts[_workouts.length - 1 - index] : null;

                          final sport = data != null ? (data['sportName'] ?? 'Sport') as String : widget.history[index].sportName;
                          final duration = data != null ? ((data['durationSeconds'] ?? 0) as num).toInt() : widget.history[index].durationSeconds;
                          final hr = data != null ? ((data['avgHr'] ?? 0) as num).toInt() : widget.history[index].avgHr;
                          final bioAge = data != null ? ((data['bioAgeResult'] ?? widget.cronoAge) as num).toInt() : widget.history[index].bioAgeResult;
                          final kcal = data != null ? ((data['caloriesBurned'] ?? 0) as num).toInt() : widget.history[index].caloriesBurned;
                          final distKm = data != null ? ((data['distanceKm'] ?? 0.0) as num).toDouble() : widget.history[index].distanceKm;
                          final steps = data != null ? ((data['steps'] ?? 0) as num).toInt() : widget.history[index].steps;
                          final source = data != null ? (data['source'] ?? 'phone') as String : 'phone';

                          DateTime date = DateTime.now();
                          if (data != null && data['date'] is Timestamp) {
                            date = (data['date'] as Timestamp).toDate();
                          } else if (data == null) {
                            date = widget.history[index].date;
                          }

                          // NOU: Format dată + oră complet
                          final dateStr = DateFormat('dd MMM yyyy', 'ro').format(date);
                          final timeStr = DateFormat('HH:mm').format(date);
                          final durStr = '${duration ~/ 60}m ${duration % 60}s';

                          IconData icon = Icons.fitness_center;
                          if (sport == 'Alergare') icon = Icons.directions_run;
                          if (sport == 'Ciclism') icon = Icons.directions_bike;
                          if (sport == 'Înot') icon = Icons.pool;
                          if (sport == 'Yoga') icon = Icons.self_improvement;
                          if (sport == 'Tenis') icon = Icons.sports_tennis;

                          final isExpanded = _expandedIndex == index;

                          return GestureDetector(
                            onTap: () => setState(() => _expandedIndex = isExpanded ? null : index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: ShapeDecoration(
                                color: AppColors.cardBg(ctx),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                        color: isExpanded ? AppColors.neonGreen.withValues(alpha: 0.5) : AppColors.border(ctx),
                                        width: isExpanded ? 1.5 : 1.0)),
                              ),
                              child: Column(
                                children: [
                                  // Rândul principal — mereu vizibil
                                  Row(children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                          color: AppColors.circleBg(ctx), borderRadius: BorderRadius.circular(10)),
                                      child: Icon(icon, color: AppColors.neonBlue, size: 24),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Row(children: [
                                        Text(sport, style: TextStyle(color: AppColors.textMain(ctx), fontWeight: FontWeight.bold, fontSize: 15)),
                                        const SizedBox(width: 6),
                                        // Badge sursă (ceas sau telefon)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: source == 'watch'
                                                ? AppColors.neonBlue.withValues(alpha: 0.15)
                                                : AppColors.neonGreen.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                                            Icon(source == 'watch' ? Icons.watch : Icons.phone_android,
                                                size: 10,
                                                color: source == 'watch' ? AppColors.neonBlue : AppColors.neonGreen),
                                            const SizedBox(width: 3),
                                            Text(source == 'watch' ? 'Ceas' : 'Telefon',
                                                style: TextStyle(
                                                    fontSize: 9,
                                                    color: source == 'watch' ? AppColors.neonBlue : AppColors.neonGreen)),
                                          ]),
                                        ),
                                      ]),
                                      const SizedBox(height: 3),
                                      // NOU: Data + ora completă
                                      Text('$dateStr • $timeStr',
                                          style: TextStyle(color: AppColors.textMuted(ctx), fontSize: 10)),
                                    ])),
                                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                      Text('$kcal kcal',
                                          style: TextStyle(color: AppColors.neonPurple, fontWeight: FontWeight.bold, fontSize: 14)),
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                            color: AppColors.circleBg(ctx), borderRadius: BorderRadius.circular(6)),
                                        child: Text('Bio: $bioAge ani',
                                            style: TextStyle(color: AppColors.neonGreen, fontSize: 10, fontWeight: FontWeight.bold)),
                                      ),
                                    ]),
                                  ]),

                                  // ==========================================
                                  // NOU: Detalii expandabile la tap
                                  // ==========================================
                                  if (isExpanded) ...[
                                    const SizedBox(height: 12),
                                    Divider(color: AppColors.border(ctx), height: 1),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _detailItem(Icons.timer, durStr, 'Durată', AppColors.neonBlue, ctx),
                                        _detailItem(Icons.favorite, '$hr bpm', 'Puls Mediu', AppColors.neonRed, ctx),
                                        _detailItem(Icons.directions_run, '$steps', 'Pași', AppColors.neonGreen, ctx),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _detailItem(Icons.route, '${distKm.toStringAsFixed(2)} km', 'Distanță', Colors.orangeAccent, ctx),
                                        _detailItem(Icons.local_fire_department, '$kcal', 'kcal Active', AppColors.neonPurple, ctx),
                                        _detailItem(Icons.monitor_heart, '$bioAge ani', 'Bio-Age', AppColors.neonGreen, ctx),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text('Apasă din nou pentru a închide',
                                        style: TextStyle(color: AppColors.textMuted(ctx), fontSize: 9),
                                        textAlign: TextAlign.center),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailItem(IconData icon, String value, String label, Color color, BuildContext ctx) {
    return Column(children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(height: 3),
      Text(value, style: TextStyle(color: AppColors.textMain(ctx), fontSize: 12, fontWeight: FontWeight.bold)),
      Text(label, style: TextStyle(color: AppColors.textMuted(ctx), fontSize: 9)),
    ]);
  }
}