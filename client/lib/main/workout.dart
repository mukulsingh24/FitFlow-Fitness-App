import '../v2/learn.dart';
import '../v2/lessons.dart';
import 'package:flutter/material.dart';
import '../v2/ui.dart' as ui;
import '../v2/training.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import 'package:table_calendar/table_calendar.dart';
import '../services/notification_service.dart';

String _count(int value, String unit) => "$value $unit${value == 1 ? '' : 's'}";

class WorkoutExercise {
  final String id;
  final String name;
  final String workoutDay;
  final int sets;
  final int reps;
  final double workingWeight;
  final bool isCustom;

  const WorkoutExercise({
    required this.id,
    required this.name,
    required this.workoutDay,
    required this.sets,
    required this.reps,
    required this.workingWeight,
    this.isCustom = false,
  });

  WorkoutExercise copyWith({
    String? name,
    String? workoutDay,
    int? sets,
    int? reps,
    double? workingWeight,
    bool? isCustom,
  }) {
    return WorkoutExercise(
      id: id,
      name: name ?? this.name,
      workoutDay: workoutDay ?? this.workoutDay,
      sets: sets ?? this.sets,
      reps: reps ?? this.reps,
      workingWeight: workingWeight ?? this.workingWeight,
      isCustom: isCustom ?? this.isCustom,
    );
  }
}

class WorkoutScreen extends StatefulWidget {
  final Map<String, dynamic>? workoutToEdit;
  final bool isEditing;

  final List? history;
  final VoidCallback? changed;
  final VoidCallback? coach;
  const WorkoutScreen({
    super.key,
    this.history,
    this.changed,
    this.coach,
    this.workoutToEdit,
    this.isEditing = false,
  });

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  static const Color primaryDark = Color(0xFF124D40);
  static const Color scaffoldBg = Color(0xFFF5F6F1);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF112D28);
  static const Color textMuted = Color(0xFF5C706A);
  static const Color softMint = Color(0xFFE5EEE6);
  static const Color border = Color(0xFFE1E7DF);
  static const Color danger = Color(0xFFC64032);

  String selectedSplit = 'Push Pull Legs';
  String selectedWorkoutDay = 'Push';
  DateTime selectedDate = DateTime.now();

  final List<WorkoutExercise> exercises = [];
  List<dynamic> workoutHistory = [];
  bool isLoadingHistory = true;
  @override
  void initState() {
    super.initState();
    if (widget.history == null && widget.workoutToEdit == null) {
      _loadWorkoutHistory();
    } else {
      workoutHistory = widget.history ?? [];
      isLoadingHistory = false;
    }
    if (widget.workoutToEdit != null) {
      _loadWorkoutForEditing();
    }
  }

  @override
  void didUpdateWidget(WorkoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.history != null && widget.history != oldWidget.history) {
      workoutHistory = widget.history ?? [];
    }
  }

  void _loadWorkoutForEditing() {
    final workout = widget.workoutToEdit!;

    selectedSplit = workout['split'];
    selectedWorkoutDay = workout['workout_day'] == 'Shoulder'
        ? 'Shoulders'
        : workout['workout_day'];
    selectedDate = DateTime.parse(workout['workout_date']);

    exercises.clear();

    final exerciseList = workout['exercises'] as List;

    for (final exercise in exerciseList) {
      final sets = exercise['sets'] as List;

      exercises.add(
        WorkoutExercise(
          id: exercise['id'].toString(),
          name: exercise['name'],
          workoutDay: selectedWorkoutDay,
          sets: sets.length,
          reps: sets.first['reps'],
          workingWeight: (sets.first['weight'] as num?)?.toDouble() ?? 0,
          isCustom: !availableExercises.contains(exercise['name']),
        ),
      );
    }
  }

  int get currentStreak {
    final dates = workoutDates;
    if (dates.isEmpty) return 0;

    final today = DateTime.now();
    DateTime current = DateTime(today.year, today.month, today.day);

    if (!dates.contains(current)) {
      current = current.subtract(const Duration(days: 1));

      if (!dates.contains(current)) {
        return 0;
      }
    }

    int streak = 0;

    while (dates.contains(current)) {
      streak++;
      current = current.subtract(const Duration(days: 1));
    }

    return streak;
  }

  Future<void> _loadWorkoutHistory() async {
    try {
      final history = await ApiService.getWorkoutHistory();

      if (!mounted) return;

      setState(() {
        workoutHistory = history;
        isLoadingHistory = false;
      });
    } catch (e) {
      debugPrint('WORKOUT HISTORY ERROR: ${e.runtimeType}');

      if (!mounted) return;

      setState(() {
        isLoadingHistory = false;
      });
    }
  }

  Set<DateTime> get workoutDates {
    return workoutHistory
        .where((w) => w['workout_day'] != 'Rest')
        .map<DateTime>((workout) {
          final date = DateTime.parse(workout['workout_date']);
          return DateTime(date.year, date.month, date.day);
        })
        .toSet();
  }

  List<String> get availableExercises => exercisesFor(selectedWorkoutDay);

  int get totalSets {
    return exercises.fold(0, (sum, exercise) => sum + exercise.sets);
  }

  int get totalReps {
    return exercises.fold(
      0,
      (sum, exercise) => sum + (exercise.sets * exercise.reps),
    );
  }

  Widget _buildWorkoutHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ui.heading('Recent workouts'),
        ui.gap(),
        if (isLoadingHistory)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          )
        else if (workoutHistory.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: const Column(
              children: [
                Icon(Icons.history_rounded, color: textMuted, size: 30),
                SizedBox(height: 10),
                Text(
                  'No workouts yet',
                  style: TextStyle(
                    color: textDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Complete your first workout to see it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textMuted, fontSize: 12),
                ),
              ],
            ),
          )
        else
          ...workoutHistory.take(5).map((workout) {
            final exerciseList = workout['exercises'] as List? ?? [];

            int totalSets = 0;

            for (final exercise in exerciseList) {
              final sets = exercise['sets'] as List? ?? [];

              totalSets += sets.length;
            }

            return InkWell(
              onTap: () {
                _showWorkoutDetails(workout);
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: softMint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.fitness_center_rounded,
                        color: primaryDark,
                      ),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            workout['workout_day']?.toString() ?? 'Workout',
                            style: const TextStyle(
                              color: textDark,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            '${_count(exerciseList.length, 'exercise')}'
                            ' • ${_count(totalSets, 'set')}',
                            style: const TextStyle(
                              color: textMuted,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 3),

                          Text(
                            workout['workout_date']?.toString() ?? '',
                            style: const TextStyle(
                              color: textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),

                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: textMuted,
                      ),
                      onSelected: (value) async {
                        if (value == 'edit') {
                          final updated = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WorkoutScreen(
                                isEditing: true,
                                workoutToEdit: workout,
                              ),
                            ),
                          );

                          if (updated == true) {
                            await _loadWorkoutHistory();
                            widget.changed?.call();
                          }
                        } else if (value == 'delete') {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (context) {
                              return AlertDialog(
                                title: const Text('Delete Workout'),
                                content: const Text(
                                  'Are you sure you want to delete this workout?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(context, false);
                                    },
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(context, true);
                                    },
                                    child: const Text(
                                      'Delete',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              );
                            },
                          );

                          if (confirm == true) {
                            try {
                              await ApiService.deleteWorkout(workout['id']);
                              widget.changed?.call();
                              await NotificationService.instance
                                  .showWorkoutDeleted()
                                  .catchError((_) {});
                              await _loadWorkoutHistory();

                              if (!mounted) return;

                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Workout deleted successfully'),
                                ),
                              );
                            } catch (e) {
                              if (!mounted) return;

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Failed to delete workout: $e'),
                                ),
                              );
                            }
                          }
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined),
                              SizedBox(width: 10),
                              Text('Edit'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, color: Colors.red),
                              SizedBox(width: 10),
                              Text('Delete'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  void _showWorkoutDetails(dynamic workout) {
    final List<dynamic> exerciseList = workout['exercises'] as List? ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),

                  Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),

                  const SizedBox(height: 20),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: softMint,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.fitness_center_rounded,
                            color: primaryDark,
                          ),
                        ),

                        const SizedBox(width: 14),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${workout['workout_day'] ?? 'Workout'} Workout',
                                style: const TextStyle(
                                  color: textDark,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                workout['workout_date']?.toString() ?? '',
                                style: const TextStyle(
                                  color: textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),

                        IconButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  const Divider(color: border, height: 1),

                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.all(22),
                      itemCount: exerciseList.length,
                      itemBuilder: (context, index) {
                        final exercise = exerciseList[index];

                        final List<dynamic> sets =
                            exercise['sets'] as List? ?? [];

                        return _buildWorkoutDetailExercise(
                          exercise['name']?.toString() ?? 'Exercise',
                          sets,
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildWorkoutDetailExercise(String exerciseName, List<dynamic> sets) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fitness_center_rounded,
                color: primaryDark,
                size: 19,
              ),

              const SizedBox(width: 9),

              Expanded(
                child: Text(
                  exerciseName,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Row(
            children: [
              Expanded(
                child: Text(
                  'SET',
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'WEIGHT',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'REPS',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          ...sets.map((set) {
            final weight = (set['weight'] as num?)?.toDouble() ?? 0;

            final weightText = weight > 0
                ? '${weight.toStringAsFixed(weight % 1 == 0 ? 0 : 1)} kg'
                : 'Bodyweight';

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${set['set_number'] ?? '-'}',
                      style: const TextStyle(
                        color: textDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  Expanded(
                    child: Text(
                      weightText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: textDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  Expanded(
                    child: Text(
                      '${set['reps'] ?? '-'}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: textDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildWorkoutGuidance() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, color: primaryDark),
              SizedBox(width: 10),
              Text(
                'Workout Guidance',
                style: TextStyle(
                  color: textDark,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          _buildGuidanceItem(
            icon: Icons.verified_outlined,
            title: 'Form First',
            description:
                'Prioritize proper technique before increasing weight.',
          ),

          _buildGuidanceItem(
            icon: Icons.trending_up_rounded,
            title: 'Progressive Overload',
            description:
                'Gradually improve your weight, reps, or overall performance.',
          ),

          _buildGuidanceItem(
            icon: Icons.battery_5_bar_rounded,
            title: 'Keep Reps in Reserve',
            description:
                'Aim to finish most working sets with about 2–3 good reps left.',
          ),

          _buildGuidanceItem(
            icon: Icons.timer_outlined,
            title: 'Rest & Recovery',
            description:
                'Take sufficient rest between sets and prioritize recovery between sessions.',
            showDivider: false,
          ),
        ],
      ),
    );
  }

  Widget _buildGuidanceItem({
    required IconData icon,
    required String title,
    required String description,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: softMint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: primaryDark, size: 19),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: textDark,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    description,
                    style: const TextStyle(
                      color: textMuted,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        if (showDivider) ...[
          const SizedBox(height: 14),
          const Divider(color: border, height: 1),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  void _editExercise(int index) {
    _showAddExerciseSheet(context, exercise: exercises[index], index: index);
  }

  bool saving = false;
  Future<void> _finishWorkout() async {
    if (saving || exercises.isEmpty) {
      return;
    }

    setState(() => saving = true);
    try {
      final workoutExercises = exercises.map((exercise) {
        return {
          'name': exercise.name,
          'sets': exercise.sets,
          'reps': exercise.reps,
          'working_weight': exercise.workingWeight,
        };
      }).toList();

      if (widget.isEditing) {
        await ApiService.updateWorkout(
          id: widget.workoutToEdit!['id'],
          split: selectedSplit,
          workoutDay: selectedWorkoutDay,
          workoutDate: selectedDate,
          exercises: workoutExercises,
        );
        await NotificationService.instance.showWorkoutUpdated().catchError(
          (_) {},
        );
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Workout updated successfully!'),
            backgroundColor: primaryDark,
          ),
        );

        Navigator.pop(context, true);
      } else {
        await ApiService.saveWorkout(
          split: selectedSplit,
          workoutDay: selectedWorkoutDay,
          workoutDate: selectedDate,
          exercises: workoutExercises,
        );
        widget.changed?.call();
        await NotificationService.instance.showWorkoutSaved().catchError(
          (_) {},
        );

        if (!mounted) return;
        if (widget.workoutToEdit != null) {
          Navigator.pop(context, true);
          return;
        }
        await _loadWorkoutHistory();
        if (!mounted) return;
        setState(() {
          exercises.clear();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Workout saved successfully!'),
            backgroundColor: primaryDark,
          ),
        );
      }
    } catch (e) {
      debugPrint('WORKOUT SAVE ERROR: ${e.runtimeType}');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save workout: $e'),
          backgroundColor: danger,
        ),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void _deleteExercise(String id) {
    setState(() {
      exercises.removeWhere((exercise) => exercise.id == id);
    });
  }

  Future<void> _chooseGroups() async {
    final selected = selectedWorkoutDay
        .split(' + ')
        .where(homeExercises.containsKey)
        .toSet();
    final result = await ui.sheet<List<String>>(
      context,
      'Workout focus',
      (c, set) => [
        ui.note(
          'Select one or more groups. Your exercises will stay in this session.',
        ),
        ui.gap(),
        for (final (title, groups) in [
          ('Training split', rotation),
          (
            'Muscle groups',
            homeExercises.keys.where((name) => !rotation.contains(name)),
          ),
        ]) ...[
          ui.label(title),
          ui.gap(6),
          Wrap(
            spacing: 6,
            children: [
              for (final group in groups)
                FilterChip(
                  label: Text(group),
                  selected: selected.contains(group),
                  onSelected: (v) => set(() {
                    if (v) {
                      selected.add(group);
                    } else {
                      selected.remove(group);
                    }
                  }),
                ),
            ],
          ),
          ui.gap(),
        ],
        if (exercises.isEmpty && !widget.isEditing)
          TextButton(
            onPressed: () => Navigator.pop(c, ['Rest']),
            child: const Text('Rest day'),
          ),
        ui.actionButton(
          'Apply focus',
          Icons.check,
          selected.isEmpty ? null : () => Navigator.pop(c, selected.toList()),
        ),
      ],
    );
    if (!mounted || result == null) return;
    setState(() {
      selectedWorkoutDay = sessionName(result);
      selectedSplit = splitFor(result);
      final available = availableExercises;
      for (int i = 0; i < exercises.length; i++) {
        exercises[i] = exercises[i].copyWith(
          workoutDay: selectedWorkoutDay,
          isCustom: !available.contains(exercises[i].name),
        );
      }
    });
  }

  Future<void> _calendar() async {
    final dates = workoutDates;
    var focused = selectedDate;
    var format = CalendarFormat.month;
    final date = await ui.sheet<DateTime>(
      context,
      'Workout date',
      (c, set) => [
        TableCalendar(
          startingDayOfWeek: StartingDayOfWeek.monday,
          firstDay: DateTime.utc(2020),
          lastDay: DateTime.utc(2035, 12, 31),
          focusedDay: focused,
          calendarFormat: format,
          availableCalendarFormats: const {
            CalendarFormat.month: 'Month',
            CalendarFormat.week: 'Week',
          },
          onFormatChanged: (v) => set(() => format = v),
          onPageChanged: (d) => focused = d,
          selectedDayPredicate: (d) => isSameDay(d, selectedDate),
          onDaySelected: (d, _) => Navigator.pop(c, d),
          eventLoader: (d) =>
              dates.contains(DateTime(d.year, d.month, d.day)) ? [true] : [],
          headerStyle: const HeaderStyle(
            titleCentered: true,
            titleTextStyle: TextStyle(fontWeight: FontWeight.bold),
          ),
          daysOfWeekHeight: 24,
          rowHeight: 42,
          calendarStyle: const CalendarStyle(
            markersMaxCount: 1,
            markerSize: 6,
            markerDecoration: BoxDecoration(
              color: ui.peach,
              shape: BoxShape.circle,
            ),
            selectedDecoration: BoxDecoration(
              color: ui.green,
              shape: BoxShape.circle,
            ),
            todayDecoration: BoxDecoration(
              color: ui.lime,
              shape: BoxShape.circle,
            ),
            todayTextStyle: TextStyle(color: ui.ink),
          ),
        ),
        ui.gap(),
        Row(
          children: [
            const Icon(Icons.circle, color: ui.peach, size: 9),
            ui.gap(6),
            ui.note('Workout logged'),
          ],
        ),
      ],
    );
    if (mounted && date != null) setState(() => selectedDate = date);
  }

  @override
  Widget build(BuildContext context) {
    final standalone = widget.workoutToEdit != null;
    final rest = selectedWorkoutDay == 'Rest';
    final streak = currentStreak;
    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: standalone
          ? AppBar(
              title: Text(widget.isEditing ? 'Edit workout' : 'Workout plan'),
            )
          : null,
      body: SafeArea(
        child: ui.page([
          if (!standalone) ...[
            ui.heading(
              'Train',
              size: 32,
              action: Chip(
                avatar: const Icon(Icons.bolt_rounded, size: 18),
                backgroundColor: ui.lime,
                label: Text(
                  streak == 0 ? 'Start a streak' : '$streak-day streak',
                ),
              ),
            ),
            ui.gap(18),
          ],
          ui.panel([
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
              ),
              onPressed: saving ? null : _calendar,
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: ui.lime,
                  ),
                  ui.gap(8),
                  Expanded(
                    child: Text(
                      DateFormat('EEE, d MMM yyyy').format(selectedDate),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, color: Colors.white70),
                ],
              ),
            ),
            const Divider(color: Colors.white24),
            ui.gap(12),
            ui.label(selectedSplit, ui.lime),
            ui.gap(5),
            Row(
              children: [
                Expanded(
                  child: Text(
                    selectedWorkoutDay,
                    style: ui.type(28, Colors.white, FontWeight.w800),
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Change workout focus',
                  style: IconButton.styleFrom(
                    backgroundColor: ui.lime,
                    foregroundColor: ui.ink,
                  ),
                  onPressed: saving ? null : _chooseGroups,
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
            ui.gap(8),
            if (rest)
              ui.note(
                'Rest day. Change focus to start a workout.',
                color: Colors.white,
              )
            else ...[
              ui.note(
                exercises.isEmpty
                    ? 'Choose your focus, then add exercises.'
                    : '${_count(exercises.length, 'exercise')}  ·  ${_count(totalSets, 'set')}  ·  ${_count(totalReps, 'rep')}',
                color: Colors.white,
              ),
              ui.gap(18),
              ui.actionButton(
                'Add exercise',
                Icons.add_rounded,
                saving ? null : () => _showAddExerciseSheet(context),
                bright: true,
              ),
            ],
          ], color: ui.ink),
          if (!standalone) ...[
            ui.gap(12),
            ui.panel([
              ui.rowLink(
                Icons.play_circle_outline_rounded,
                'Learn exercises',
                'Animated demos with voice guidance',
                () => ui.open(context, const ExerciseLibrary()),
                color: ui.lime,
              ),
            ], padding: 8),
          ],
          if (exercises.isNotEmpty) ...[
            ui.gap(20),
            ui.heading('Exercises'),
            ui.gap(6),
            ui.note('Tap to edit sets, reps or load. Swipe left to remove.'),
            ui.gap(12),
            for (final (i, e) in exercises.indexed)
              Dismissible(
                key: ValueKey(e.id),
                direction: saving
                    ? DismissDirection.none
                    : DismissDirection.endToStart,
                onDismissed: (_) => _deleteExercise(e.id),
                background: Container(
                  alignment: Alignment.centerRight,
                  color: danger,
                  padding: const EdgeInsets.all(18),
                  child: const Icon(Icons.delete_outline, color: Colors.white),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ui.panel([
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      leading: CircleAvatar(
                        backgroundColor: ui.haze,
                        child: Text('${i + 1}', style: ui.type(15)),
                      ),
                      title: Text(e.name, style: ui.type(15)),
                      subtitle: ui.note(
                        '${_count(e.sets, 'set')} × ${_count(e.reps, 'rep')}${e.workingWeight > 0 ? ' · ${e.workingWeight} kg' : ''}',
                      ),
                      trailing: lessonFor(e.name) == null
                          ? const Icon(Icons.edit_outlined, size: 20)
                          : IconButton(
                              tooltip: 'Watch ${e.name}',
                              icon: const Icon(
                                Icons.play_circle_outline_rounded,
                                color: ui.green,
                              ),
                              onPressed: () =>
                                  ui.open(context, DemoPlayer(e.name)),
                            ),
                      onTap: saving ? null : () => _editExercise(i),
                    ),
                  ], padding: 8),
                ),
              ),
            ui.gap(8),
            ui.actionButton(
              saving
                  ? 'Saving…'
                  : widget.isEditing
                  ? 'Update workout'
                  : 'Finish workout',
              Icons.check_circle_outline_rounded,
              saving ? null : _finishWorkout,
            ),
          ],
          if (widget.coach != null) ...[
            ui.gap(18),
            ui.panel(
              [
                AspectRatio(
                  aspectRatio: 2.4,
                  child: Image.asset('assets/train.png', fit: BoxFit.cover),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: ui.rowLink(
                    Icons.auto_awesome_rounded,
                    'Plan with Flow coach',
                    'Try shoulders + legs',
                    widget.coach!,
                    color: ui.lime,
                    end: const Icon(Icons.north_east_rounded),
                  ),
                ),
              ],
              padding: 0,
              tap: widget.coach,
            ),
          ],
          if (!standalone) ...[
            ui.gap(24),
            _buildWorkoutHistory(),
            ui.gap(16),
            _buildWorkoutGuidance(),
          ],
        ]),
      ),
    );
  }

  void _showAddExerciseSheet(
    BuildContext context, {
    WorkoutExercise? exercise,
    int? index,
  }) {
    if (selectedWorkoutDay == 'Rest') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Rest day selected. Recovery is part of your training.',
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddExerciseSheet(
        workoutDay: selectedWorkoutDay,
        availableExercises: availableExercises,
        exercise: exercise,
      ),
    ).then((result) {
      if (mounted && result is WorkoutExercise) {
        setState(() {
          if (index == null) {
            exercises.add(result);
          } else {
            exercises[index] = result;
          }
        });
      }
    });
  }
}

class _AddExerciseSheet extends StatefulWidget {
  final String workoutDay;
  final List<String> availableExercises;
  final WorkoutExercise? exercise;

  const _AddExerciseSheet({
    required this.workoutDay,
    required this.availableExercises,
    this.exercise,
  });

  @override
  State<_AddExerciseSheet> createState() => _AddExerciseSheetState();
}

class _AddExerciseSheetState extends State<_AddExerciseSheet> {
  static const Color primary = Color(0xFF086651);
  static const Color primaryDark = Color(0xFF124D40);
  static const Color scaffoldBg = Color(0xFFF5F6F1);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF112D28);
  static const Color textMuted = Color(0xFF5C706A);
  static const Color border = Color(0xFFE1E7DF);

  final _formKey = GlobalKey<FormState>();

  final TextEditingController customExerciseController =
      TextEditingController();

  final TextEditingController setsController = TextEditingController(text: '3');

  final TextEditingController repsController = TextEditingController(
    text: '10',
  );

  final TextEditingController weightController = TextEditingController();

  String? selectedExercise;

  bool isCustomExercise = false;

  @override
  void initState() {
    super.initState();

    if (widget.exercise != null) {
      final e = widget.exercise!;

      selectedExercise = e.name;
      isCustomExercise = e.isCustom;

      if (e.isCustom) {
        customExerciseController.text = e.name;
      }

      setsController.text = e.sets.toString();
      repsController.text = e.reps.toString();

      if (e.workingWeight > 0) {
        weightController.text = e.workingWeight.toString();
      }
    } else {
      if (widget.availableExercises.isNotEmpty) {
        selectedExercise = widget.availableExercises.first;
      }
    }
  }

  @override
  void dispose() {
    customExerciseController.dispose();
    setsController.dispose();
    repsController.dispose();
    weightController.dispose();

    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final String exerciseName;

    if (isCustomExercise) {
      exerciseName = customExerciseController.text.trim();
    } else {
      if (selectedExercise == null) {
        return;
      }

      exerciseName = selectedExercise!;
    }
    final exercise = WorkoutExercise(
      id:
          widget.exercise?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: exerciseName,
      workoutDay: widget.workoutDay,
      sets: int.parse(setsController.text.trim()),
      reps: int.parse(repsController.text.trim()),
      workingWeight: weightController.text.trim().isEmpty
          ? 0
          : double.parse(weightController.text.trim()),
      isCustom: isCustomExercise,
    );

    Navigator.pop(context, exercise);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: const BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
          child: SafeArea(
            top: false,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: border,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    widget.exercise == null ? 'Add exercise' : 'Edit exercise',
                    style: const TextStyle(
                      color: textDark,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    '${widget.workoutDay} Workout',
                    style: const TextStyle(
                      color: primaryDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 20),

                  DropdownButtonFormField<String>(
                    initialValue: isCustomExercise
                        ? 'Custom Exercise'
                        : selectedExercise,
                    isExpanded: true,
                    dropdownColor: surface,
                    style: const TextStyle(
                      color: textDark,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: textMuted,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Exercise',
                      prefixIcon: const Icon(
                        Icons.fitness_center_rounded,
                        color: primaryDark,
                      ),
                      filled: true,
                      fillColor: scaffoldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: primary,
                          width: 1.6,
                        ),
                      ),
                    ),
                    items: [
                      ...widget.availableExercises.map(
                        (exercise) => DropdownMenuItem<String>(
                          value: exercise,
                          child: Text(
                            exercise,
                            style: const TextStyle(color: textDark),
                          ),
                        ),
                      ),
                      const DropdownMenuItem<String>(
                        value: 'Custom Exercise',
                        child: Text(
                          '+ Custom Exercise',
                          style: TextStyle(
                            color: primaryDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        if (value == 'Custom Exercise') {
                          isCustomExercise = true;
                          selectedExercise = null;
                        } else {
                          isCustomExercise = false;
                          selectedExercise = value;
                          customExerciseController.clear();
                        }
                      });
                    },
                  ),

                  if (!isCustomExercise &&
                      selectedExercise != null &&
                      lessonFor(selectedExercise!) != null)
                    TextButton.icon(
                      onPressed: () =>
                          ui.open(context, DemoPlayer(selectedExercise!)),
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Watch demo'),
                    ),
                  if (isCustomExercise) ...[
                    const SizedBox(height: 14),

                    _buildField(
                      controller: customExerciseController,
                      label: 'Custom Exercise Name',
                      hint: 'e.g. Dumbbell Pullover',
                      icon: Icons.edit_outlined,
                      keyboardType: TextInputType.text,
                      validator: (value) {
                        if (!isCustomExercise) {
                          return null;
                        }

                        if (value == null || value.trim().isEmpty) {
                          return 'Enter an exercise name';
                        }

                        return null;
                      },
                    ),
                  ],

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      Expanded(
                        child: _buildField(
                          controller: setsController,
                          label: 'Sets',
                          hint: '3',
                          icon: Icons.repeat_rounded,
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            final number = int.tryParse(value ?? '');

                            if (number == null || number <= 0 || number > 20) {
                              return '1-20';
                            }

                            return null;
                          },
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: _buildField(
                          controller: repsController,
                          label: 'Reps',
                          hint: '10',
                          icon: Icons.format_list_numbered_rounded,
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            final number = int.tryParse(value ?? '');

                            if (number == null || number <= 0 || number > 100) {
                              return '1-100';
                            }

                            return null;
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  _buildField(
                    controller: weightController,
                    label: 'Working Weight (kg)',
                    hint: 'Leave empty for bodyweight',
                    icon: Icons.monitor_weight_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return null;
                      }

                      final number = double.tryParse(value.trim());

                      if (number == null ||
                          !number.isFinite ||
                          number < 0 ||
                          number > 500) {
                        return 'Enter a valid weight';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 22),

                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        widget.exercise == null
                            ? 'ADD TO WORKOUT'
                            : 'UPDATE EXERCISE',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.6,
                        ),
                      ),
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

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required TextInputType keyboardType,
    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(color: textDark, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: primaryDark, size: 20),
        labelStyle: const TextStyle(color: textMuted),
        hintStyle: const TextStyle(color: Color(0xFFB6C0BA), fontSize: 12.5),
        filled: true,
        fillColor: scaffoldBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFC64032)),
        ),
      ),
      validator: validator,
    );
  }
}
