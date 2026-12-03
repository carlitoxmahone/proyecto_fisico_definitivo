import 'package:flutter/material.dart';

import '../models/imported_workout_routine.dart';
import '../models/saved_habits_summary.dart';
import '../models/saved_workout_summary.dart';
import '../models/training_profile.dart';
import '../models/user_assessment_data.dart';
import '../services/local_storage_service.dart';
import 'assessment_screen.dart';
import 'exercise_library_screen.dart';
import 'free_workout_screen.dart';
import 'habits_history_screen.dart';
import 'habits_screen.dart';
import 'import_workout_pdf_screen.dart';
import 'imported_routines_screen.dart';
import 'nutrition_screen.dart';
import 'training_profile_screen.dart';
import 'weekly_plan_screen.dart';
import 'welcome_screen.dart';
import 'workout_history_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.data});

  final UserAssessmentData data;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<_DashboardData> _overview = _loadDashboard();

  UserAssessmentData get data => widget.data;

  static Future<_DashboardData> _loadDashboard() async {
    final (workouts, habits, profile, library) = await (
      LocalStorageService.getWorkoutHistory(),
      LocalStorageService.getHabitsHistory(),
      LocalStorageService.getTrainingProfile(),
      LocalStorageService.getImportedRoutines(),
    ).wait;
    return (
      workouts: workouts,
      habits: habits,
      profile: profile,
      lastWorkout:
          workouts.firstOrNull ?? await LocalStorageService.getLastWorkout(),
      lastHabits:
          habits.firstOrNull ?? await LocalStorageService.getLastHabits(),
      activeRoutine: library.routines
          .where((routine) => routine.id == library.activeId)
          .firstOrNull,
    );
  }

  void _refresh() {
    setState(() => _overview = _loadDashboard());
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _refresh();
  }

  Future<void> _importRoutine() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ImportWorkoutPdfScreen()),
    );
    if (mounted && saved == true) {
      await _open(const ImportedRoutinesScreen());
    }
  }

  void _reopenAssessment() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => WelcomeScreen(initialData: data)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 65,
        title: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.fitness_center_rounded,
                  color: colors.onPrimary,
                  size: 19,
                ),
              ),
            ),
            const SizedBox(width: 11),
            const Flexible(child: Text('Proyecto Físico')),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: FutureBuilder<_DashboardData>(
              future: _overview,
              builder: (context, snapshot) {
                final overview = snapshot.data;
                final routine = overview?.activeRoutine;
                final profile =
                    overview?.profile ?? TrainingProfile.defaultProfile;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                  children: [
                    Text(
                      'Hola, ${data.name}',
                      style: theme.textTheme.headlineLarge,
                    ),
                    if (data.currentGoal.isNotEmpty)
                      Text(
                        data.currentGoal,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    const SizedBox(height: 17),
                    _WorkoutHero(
                      routine: routine,
                      onOpen: () => _open(
                        routine == null
                            ? WeeklyPlanScreen(data: data)
                            : const ImportedRoutinesScreen(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _DashboardActions(
                      children: [
                        _DashboardAction(
                          icon: Icons.view_list_rounded,
                          label: 'Mis rutinas',
                          onTap: () => _open(const ImportedRoutinesScreen()),
                        ),
                        _DashboardAction(
                          icon: Icons.picture_as_pdf_outlined,
                          label: 'Importar rutina PDF',
                          onTap: _importRoutine,
                        ),
                        _DashboardAction(
                          icon: Icons.add_circle_outline,
                          label: 'Entrenamiento libre',
                          onTap: () => _open(FreeWorkoutScreen(data: data)),
                        ),
                        _DashboardAction(
                          icon: Icons.history_rounded,
                          label: 'Historial de entrenamientos',
                          onTap: () => _open(const WorkoutHistoryScreen()),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text('Tu semana', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    if (overview != null)
                      _WeekCard(overview: overview)
                    else if (snapshot.hasError)
                      ListTile(
                        title: const Text('No se pudo cargar el progreso.'),
                        trailing: TextButton(
                          onPressed: _refresh,
                          child: const Text('Reintentar'),
                        ),
                      )
                    else
                      const LinearProgressIndicator(),
                    const SizedBox(height: 22),
                    Text(
                      'Hábitos y nutrición',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 10),
                    _DashboardActions(
                      children: [
                        _DashboardAction(
                          icon: Icons.water_drop_outlined,
                          label: 'Registrar agua y pasos',
                          onTap: () => _open(HabitsScreen(data: data)),
                        ),
                        _DashboardAction(
                          icon: Icons.restaurant_outlined,
                          label: 'Comidas recomendadas',
                          onTap: () => _open(NutritionScreen(data: data)),
                        ),
                        _DashboardAction(
                          icon: Icons.date_range_outlined,
                          label: 'Historial de hábitos',
                          onTap: () => _open(const HabitsHistoryScreen()),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text('Plan y perfil', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.calendar_month_outlined),
                            title: const Text('Plan guiado'),
                            subtitle: const Text(
                              'Adaptación · 4 semanas · A / B / C',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(WeeklyPlanScreen(data: data)),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.menu_book_outlined),
                            title: const Text('Biblioteca de ejercicios'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(const ExerciseLibraryScreen()),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.tune_rounded),
                            title: const Text('Perfil de entrenamiento'),
                            subtitle: Text(
                              '${profile.goal} · ${profile.level}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(
                              TrainingProfileScreen(initialProfile: profile),
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.person_outline_rounded),
                            title: const Text('Evaluación inicial'),
                            subtitle: Text(
                              '${data.weightKg} kg · ${data.waistCm} cm de cintura',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                _open(AssessmentScreen(initialData: data)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _reopenAssessment,
                        child: const Text('Volver al inicio'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

typedef _DashboardData = ({
  List<SavedWorkoutSummary> workouts,
  List<SavedHabitsSummary> habits,
  TrainingProfile profile,
  SavedWorkoutSummary? lastWorkout,
  SavedHabitsSummary? lastHabits,
  ImportedWorkoutRoutine? activeRoutine,
});

class _WorkoutHero extends StatelessWidget {
  const _WorkoutHero({required this.routine, required this.onOpen});

  final ImportedWorkoutRoutine? routine;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFF192834))),
          Positioned.fill(
            child: Image.asset(
              'assets/design/workout_hero.webp',
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              excludeFromSemantics: true,
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xF510171E),
                    Color(0xCE10171E),
                    Color(0x1C10171E),
                  ],
                  stops: [0, .52, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Entrena hoy',
                  style: theme.textTheme.headlineSmall?.copyWith(fontSize: 30),
                ),
                const SizedBox(height: 4),
                Text(
                  routine?.name ?? 'Plan de fuerza A / B / C',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 15),
                FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(
                    routine == null ? 'Ver plan semanal' : 'Abrir rutina',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardActions extends StatelessWidget {
  const _DashboardActions({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columnCount = constraints.maxWidth >= 740
          ? children.length
          : constraints.maxWidth >= 305
          ? 2
          : 1;
      const gap = 9.0;
      final width =
          (constraints.maxWidth - gap * (columnCount - 1)) / columnCount;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _DashboardAction extends StatelessWidget {
  const _DashboardAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            child: Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 9),
                Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.overview});

  final _DashboardData overview;

  DateTime? _date(String? iso, String text) =>
      (DateTime.tryParse(iso ?? '') ?? DateTime.tryParse(text))?.toLocal();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
    bool thisWeek(DateTime? date) =>
        date != null && !date.isBefore(monday) && date.isBefore(nextMonday);

    final workouts = overview.workouts.where(
      (item) => thisWeek(_date(item.savedAtIso, item.savedAtText)),
    );
    final habits = overview.habits.where(
      (item) => thisWeek(_date(item.savedAtIso, item.savedAtText)),
    );
    final today = overview.lastHabits;
    final todayDate = today == null
        ? null
        : _date(today.savedAtIso, today.savedAtText);
    final hasTodayHabits =
        todayDate != null && DateUtils.isSameDay(todayDate, now);
    final latest = overview.lastWorkout;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _WeeklyGoal(
              label: 'Sesiones',
              count: workouts.length,
              goal: 3,
              color: colors.primary,
            ),
            const SizedBox(height: 12),
            _WeeklyGoal(
              label: 'Cardio',
              count: workouts.where((item) => item.cardioCompleted).length,
              goal: 3,
              color: colors.secondary,
            ),
            const SizedBox(height: 12),
            _WeeklyGoal(
              label: 'Hábitos',
              count: habits.length,
              goal: 5,
              color: colors.tertiary,
            ),
            if (hasTodayHabits || latest != null) ...[
              const SizedBox(height: 10),
              const Divider(),
              if (hasTodayHabits && today != null)
                Text(
                  'Hoy · ${today.waterGlasses} vasos · ${today.steps} pasos',
                ),
              if (latest != null)
                Text(
                  'Último entrenamiento · ${latest.workoutName}',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeeklyGoal extends StatelessWidget {
  const _WeeklyGoal({
    required this.label,
    required this.count,
    required this.goal,
    required this.color,
  });

  final String label;
  final int count;
  final int goal;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            '$count / $goal',
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: 5),
      LinearProgressIndicator(
        value: (count / goal).clamp(0, 1).toDouble(),
        minHeight: 5,
        borderRadius: BorderRadius.circular(5),
        color: color,
        semanticsLabel: '$label esta semana',
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      ),
    ],
  );
}
