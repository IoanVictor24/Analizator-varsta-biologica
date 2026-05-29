import 'dart:convert';
import 'dart:math';

class UserData {
  String name;
  int age;
  int weight;
  int height;
  int restingHr;
  double sleepDuration;
  int dailySteps;
  String? profileImagePath; // NOU: calea locală spre poza de profil

  UserData({
    required this.name,
    required this.age,
    required this.weight,
    required this.height,
    required this.restingHr,
    required this.sleepDuration,
    required this.dailySteps,
    this.profileImagePath,
  });
}

class WorkoutRecord {
  final String sportName;
  final int durationSeconds;
  final int avgHr;
  final int bioAgeResult;
  final int caloriesBurned;
  final double distanceKm;  // NOU
  final int steps;           // NOU
  final DateTime date;

  WorkoutRecord({
    required this.sportName,
    required this.durationSeconds,
    required this.avgHr,
    required this.bioAgeResult,
    required this.caloriesBurned,
    this.distanceKm = 0.0,
    this.steps = 0,
    required this.date,
  });
}

// ==========================================
// MODEL STATISTIC KAGGLE COMPLET OPTIMIZAT
// ==========================================
class KaggleBioAgePredictor {
  static const String kaggleModelJson = '''
  {
    "coefficients": {
      "base_vitality": 60.0,
      "sleep_target": 8.0,
      "sleep_weight": 4.5,
      "steps_weight_per_1k": 2.5,
      "hr_penalty_weight": 0.4
    }
  }
  ''';

  static double calculateVitalityIndex(UserData user, {int workoutAvgHr = 0}) {
    final Map<String, dynamic> model = jsonDecode(kaggleModelJson);
    final coef = model['coefficients'] as Map<String, dynamic>;

    double vitality = coef['base_vitality'];

    double sleepDelta = user.sleepDuration - (coef['sleep_target'] as num).toDouble();
    vitality += sleepDelta * (coef['sleep_weight'] as num).toDouble();

    vitality += (user.dailySteps / 1000) * (coef['steps_weight_per_1k'] as num).toDouble();

    int hrDelta = user.restingHr - 60;
    vitality -= hrDelta * (coef['hr_penalty_weight'] as num).toDouble();

    if (workoutAvgHr > 0 && workoutAvgHr < 130) {
      vitality += 8.0;
    }

    return (vitality / 100.0).clamp(0.15, 1.0);
  }

  static int calculateBioAge(UserData user, {int workoutAvgHr = 0}) {
    double vitality = calculateVitalityIndex(user, workoutAvgHr: workoutAvgHr);
    double ageOffset = (0.60 - vitality) * 15.0;
    int finalBioAge = (user.age + ageOffset).round();
    if (finalBioAge < 18) finalBioAge = 18;
    return finalBioAge;
  }

  static int calculateCalories(int avgHr, int weight, int age, int durationSeconds) {
    if (avgHr == 0 || durationSeconds == 0) return 0;
    double timeInMinutes = durationSeconds / 60.0;
    double kcal = ((age * 0.2017) + (weight * 0.1988) + (avgHr * 0.6309) - 55.0969) * timeInMinutes / 4.184;
    return kcal.isNegative ? 0 : kcal.round();
  }

  // NOU: Calculează distanța în km din pași
  static double calculateDistanceKm(int steps) {
    // Lungime medie pas: 0.762m (din dataset Kaggle)
    return (steps * 0.762) / 1000.0;
  }

  // ==========================================
  // NOU: Sfaturi personalizate post-antrenament în română
  // ==========================================
  // ==========================================
  // Sfaturi personalizate cu "Personalitate AI"
  // ==========================================
  static List<String> generatePostWorkoutAdvice(UserData user, {
    required int avgHr,
    required int durationSeconds,
    required int bioAgeResult,
    required int caloriesBurned,
  }) {
    List<String> sfaturi = [];
    final Random rng = Random();

    // Funcție internă rapidă pentru a extrage o frază la întâmplare dintr-o listă
    String randomPick(List<String> options) => options[rng.nextInt(options.length)];

    int ageDifference = bioAgeResult - user.age;
    int minute = durationSeconds ~/ 60;

    // 1. ANALIZĂ VÂRSTĂ BIOLOGICĂ (Armată vs. Mere)
    if (ageDifference <= -3) {
      sfaturi.add(randomPick([
        '🎖️ Ești o mașinărie! Vârsta ta biologică e cu mult sub cea reală. Ești gata de armată, trupele speciale te așteaptă!',
        '🦸‍♂️ Incredibil! Genetica și munca ta fac o echipă de nota 10. Practic întinerești văzând cu ochii.',
        '🔥 Vârsta biologică arată că ești cu ${user.age - bioAgeResult} ani mai tânăr. Ești invincibil azi!'
      ]));
    } else if (ageDifference <= 0) {
      sfaturi.add(randomPick([
        '✅ Formă excelentă! Te menții tânăr și sistemul tău funcționează optim. Ține-o tot așa!',
        '🌟 Vârsta ta biologică ($bioAgeResult ani) este sub cea reală. Ești pe drumul cel bun!',
        '💪 Echilibru perfect între antrenament și recuperare. Ești exact unde trebuie să fii.'
      ]));
    } else if (ageDifference <= 3) {
      sfaturi.add(randomPick([
        '⚠️ Corpul tău a resimțit un pic de stres azi. Ești cam ruginit, ar fi cazul să lași fast-food-ul și să mănânci mai multe mere.',
        '📉 Vârsta biologică a crescut ușor. Încearcă să îmbunătățești calitatea somnului și hidratarea.',
        '🛋️ Senzorii mei îmi spun că ai cam lenevit în ultima vreme. E timpul să luăm antrenamentele în serios!'
      ]));
    } else {
      sfaturi.add(randomPick([
        '🚑 Houston, avem o problemă! Vârsta biologică a explodat. Ai nevoie de odihnă urgentă și un program mult mai blând.',
        '🛑 Epuizare detectată! Corpul tău se simte cu $ageDifference ani mai bătrân azi. Relaxează-te și bea multă apă.',
        '🐢 Sistemul e pe avarie. Fără scuze: diseară te culci devreme și mâine mănânci doar chestii verzi!'
      ]));
    }

    // 2. ANALIZĂ PULS
    if (avgHr > 160) {
      sfaturi.add(randomPick([
        '❤️ Ai avut inima la turație maximă ($avgHr bpm). Asigură-te că faci un "cool-down" corect și nu te oprești brusc.',
        '🏎️ Motorul tău a fost în zona roșie! Ai grijă să nu exagerezi, inima ta a muncit din greu.',
      ]));
    } else if (avgHr >= 110 && avgHr <= 150) {
      sfaturi.add(randomPick([
        '💚 Puls ideal pentru arderea grăsimilor ($avgHr bpm). Zona aerobă perfectă!',
        '🎯 Puls de manual! Ai menținut un ritm cardiac optim pe toată durata sesiunii.',
      ]));
    } else if (avgHr > 0 && avgHr < 90 && minute > 2) {
      sfaturi.add(randomPick([
        '⚡ Pulsul tău abia a trecut de $avgHr bpm. Data viitoare crește intensitatea, de-abia te-ai încălzit!',
        '🐌 Ai puls de broască țestoasă adormită. Sper că ai venit aici să faci sport, nu doar să te plimbi!',
      ]));
    }

    // 3. ANALIZĂ TIMP ȘI CALORII
    if (caloriesBurned > 500) {
      sfaturi.add(randomPick([
        '🍔 Ai ars $caloriesBurned kcal! Te-ai scos, diseară poți mânca un burger fără nicio vinovăție.',
        '☄️ Combustie masivă de calorii! Corpul tău a fost o adevărată uzină energetică azi.',
      ]));
    } else if (caloriesBurned > 0 && caloriesBurned <= 150 && minute > 5) {
      sfaturi.add(randomPick([
        '🥗 Ai ars $caloriesBurned kcal. Un snack sănătos ușor (ex: un măr sau iaurt) te va ajuta la recuperare.',
        '🔋 Consum redus de energie. Bun pentru recuperare, dar nu te aștepta să slăbești doar cu atât.',
      ]));
    }

    if (minute < 5 && minute > 0) {
      sfaturi.add(randomPick([
        '⏱️ $minute minute de efort? Nici măcar nu ai apucat să transpiri! Data viitoare vreau să văd măcar 15 minute.',
        '👀 Asta a fost tot? Ai oprit ceasul din greșeală sau te-ai plictisit repede?',
      ]));
    } else if (minute >= 45) {
      sfaturi.add('🏆 Sesiune lungă de $minute minute! Ești un maratonist adevărat. Nu uita să te hidratezi.');
    }

    // 4. SFATURI BONUS DE FINAL (Random mereu)
    final sfaturiBonus = [
      '💧 Reamintire: Bea cel puțin 500ml apă în ora de după antrenament.',
      '🧘 Streching-ul de 5-10 minute după sesiune reduce riscul de accidentare cu 30%. Nu sări peste el!',
      '🛁 Un duș cu apă mai rece după antrenament reduce inflamația musculară și te revigorează.',
      '📊 Ține minte: Consecvența bate intensitatea. Mai bine 3 zile lejer, decât o zi extremă și 6 de pauză.',
      '🤖 AI-ul te veghează! Fiecare antrenament salvat te face mai bun. Ne vedem la următoarea sesiune!',
    ];
    sfaturi.add(randomPick(sfaturiBonus));

    return sfaturi;
  }
}