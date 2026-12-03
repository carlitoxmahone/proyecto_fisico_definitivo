import 'package:flutter/material.dart';

import '../models/imported_workout_routine.dart';
import '../services/local_storage_service.dart';
import 'import_workout_pdf_screen.dart';
import 'imported_workout_screen.dart';

class ImportedRoutinesScreen extends StatefulWidget {
  const ImportedRoutinesScreen({super.key});

  @override
  State<ImportedRoutinesScreen> createState() => _ImportedRoutinesScreenState();
}

class _ImportedRoutinesScreenState extends State<ImportedRoutinesScreen> {
  late Future<ImportedRoutineLibrary> _routines =
      LocalStorageService.getImportedRoutines();
  bool _busy = false;

  Future<void> _select(String id) =>
      _change(() => LocalStorageService.setActiveRoutine(id));

  Future<void> _import() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ImportWorkoutPdfScreen()),
    );
    if (mounted && saved == true) {
      setState(() => _routines = LocalStorageService.getImportedRoutines());
    }
  }

  Future<void> _open(ImportedWorkoutRoutine routine, PlannedWorkoutDay day) =>
      _change(() async {
        final draft = await LocalStorageService.getImportedDraft(
          routine.id,
          day.id,
        );
        final history = await LocalStorageService.getWorkoutHistory();
        if (!mounted) return;
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => ImportedWorkoutScreen(
              routine: routine,
              day: day,
              draft: draft,
              history: history,
            ),
          ),
        );
      });

  Future<void> _change(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        setState(() => _routines = LocalStorageService.getImportedRoutines());
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudieron cargar o guardar los datos de la rutina.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mis rutinas')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: FutureBuilder(
          future: _routines,
          builder: (context, snapshot) {
            final library = snapshot.data;
            if (snapshot.hasError) {
              return const Center(
                child: Text('No se pudieron cargar las rutinas guardadas.'),
              );
            }
            if (library == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final active = library.routines
                .where((routine) => routine.id == library.activeId)
                .firstOrNull;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : _import,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Importar rutina PDF'),
                ),
                if (_busy) const LinearProgressIndicator(),
                if (library.routines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Todavía no tienes rutinas importadas.'),
                  ),
                const SizedBox(height: 10),
                for (final routine in library.routines)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.view_list_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(routine.name),
                      subtitle: Text(routine.documentName),
                      trailing: routine.id == library.activeId
                          ? const Chip(label: Text('Activa'))
                          : const Icon(Icons.chevron_right),
                      onTap: _busy || routine.id == library.activeId
                          ? null
                          : () => _select(routine.id),
                    ),
                  ),
                if (active != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Días de ${active.name}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  for (final day in active.days)
                    Card(
                      child: ListTile(
                        title: Text('Día ${day.ordinal} · ${day.name}'),
                        subtitle: Text(
                          [
                            ?day.weekday,
                            '${day.exercises.length} ejercicios',
                            '${day.effectiveSets} series con objetivo',
                          ].join(' · '),
                        ),
                        trailing: CircleAvatar(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: .14),
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.primary,
                          child: const Icon(Icons.play_arrow_rounded),
                        ),
                        onTap: _busy ? null : () => _open(active, day),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}
