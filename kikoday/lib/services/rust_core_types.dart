class QuickNutrition {
  final String name;
  final int calories;
  final int carbsG;
  final int sugarG;
  final int proteinG;
  final int fatG;
  final int fiberG;
  final int sodiumMg;
  final int healthScore;
  final String glycemicLevel; // rendah | sedang | tinggi
  final String mealType; // sarapan | siang | camilan | malam
  final double sugarTeaspoons;
  final String sugarStatus; // aman | waspada | berlebih
  final String sugarWarning;
  final bool computedByRust;

  const QuickNutrition({
    required this.name,
    required this.calories,
    required this.carbsG,
    required this.sugarG,
    required this.proteinG,
    required this.fatG,
    required this.fiberG,
    required this.sodiumMg,
    required this.healthScore,
    required this.glycemicLevel,
    required this.mealType,
    required this.sugarTeaspoons,
    required this.sugarStatus,
    required this.sugarWarning,
    required this.computedByRust,
  });

  Map<String, dynamic> toApiMap() => {
        'name': name,
        'type': mealType,
        'calories': calories,
        'carbsG': carbsG,
        'sugarG': sugarG,
        'proteinG': proteinG,
        'fatG': fatG,
        'fiberG': fiberG,
        'sodiumMg': sodiumMg,
        'healthScore': healthScore,
        'glycemicLevel': glycemicLevel,
        'sugarWarning': sugarWarning,
        'tip': sugarG >= 18
            ? 'Trik sehat: imbangi dengan 2 gelas air putih & jalan kaki 10 menit.'
            : 'Estimasi instan offline Balay Core. Lengkapi sayur & air putih ya!',
        'items': const [],
      };
}

class BotIntent {
  final String action; // none | summary | mealSchedule | logMeal | addWater | addRun | addNote
  final int waterGlasses;
  final double targetKm;
  final String? mealType;

  const BotIntent({
    required this.action,
    this.waterGlasses = 0,
    this.targetKm = 0.0,
    this.mealType,
  });
}
