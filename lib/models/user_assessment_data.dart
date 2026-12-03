class UserAssessmentData {
  const UserAssessmentData({
    required this.name,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.waistCm,
    required this.currentGoal,
    required this.visualGoal,
    required this.trainingDays,
    required this.hasNightShift,
  });

  final String name;
  final String age;
  final String heightCm;
  final String weightKg;
  final String waistCm;
  final String currentGoal;
  final String visualGoal;
  final String trainingDays;
  final bool hasNightShift;

  Map<String, Object> toJson() => {
    'name': name,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'waistCm': waistCm,
    'currentGoal': currentGoal,
    'visualGoal': visualGoal,
    'trainingDays': trainingDays,
    'hasNightShift': hasNightShift,
  };

  factory UserAssessmentData.fromJson(Map<String, dynamic> json) =>
      UserAssessmentData(
        name: json['name'] as String,
        age: json['age'] as String,
        heightCm: json['heightCm'] as String,
        weightKg: json['weightKg'] as String,
        waistCm: json['waistCm'] as String,
        currentGoal: json['currentGoal'] as String,
        visualGoal: json['visualGoal'] as String,
        trainingDays: json['trainingDays'] as String,
        hasNightShift: json['hasNightShift'] as bool,
      );
}
