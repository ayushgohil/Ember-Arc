import '../l10n/strings.dart';
import 'package:flutter/painting.dart' show Color;

import 'health.dart';
import 'streak.dart';

/// A ready-made habit the New habit screen can fill in. [target] is a number
/// of completions, or minutes for a timed habit.
class HabitTemplate {
  const HabitTemplate({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.color,
    this.taskType = HabitTaskType.normal,
    this.target = 1,
    this.health = HealthMetric.none,
    this.unit = '',
    this.step = 1,
    this.sessionMinutes = 0,
  });

  final String id;
  final String name;
  final String iconKey;
  final Color color;
  final HabitTaskType taskType;
  final int target;
  final HealthMetric health;

  /// What the target is counted in, and how much one tap adds.
  final String unit;
  final int step;

  /// For a timed habit, the length of one session (0 = a single session).
  final int sessionMinutes;
}

List<HabitTemplate> get habitTemplates => [
  HabitTemplate(id: 'water', name: strings.drinkWater, iconKey: 'water', color: const Color(0xFF3DA5FF), target: 2000, unit: 'ml', step: 250),
  HabitTemplate(id: 'read', name: strings.read, iconKey: 'book', color: const Color(0xFFFFB347), taskType: HabitTaskType.timed, target: 20),
  HabitTemplate(id: 'steps', name: strings.walkSteps, iconKey: 'walk', color: const Color(0xFF4CC47A), target: 8000, health: HealthMetric.steps),
  HabitTemplate(id: 'meditate', name: strings.meditate, iconKey: 'meditate', color: const Color(0xFFC77DFF), taskType: HabitTaskType.timed, target: 10),
  HabitTemplate(id: 'workout', name: strings.workout, iconKey: 'fitness', color: const Color(0xFFFF6B2C), taskType: HabitTaskType.timed, target: 30, health: HealthMetric.exercise),
  HabitTemplate(id: 'sleep', name: strings.sleepHours, iconKey: 'sleep', color: const Color(0xFF8E7CFF), taskType: HabitTaskType.timed, target: 480, health: HealthMetric.sleep),
  HabitTemplate(id: 'brush', name: strings.brushTeeth, iconKey: 'brush', color: const Color(0xFF4DD0E1), taskType: HabitTaskType.timed, target: 6, sessionMinutes: 3),
  HabitTemplate(id: 'focus', name: strings.focusSessions, iconKey: 'timer', color: const Color(0xFFFF7043), taskType: HabitTaskType.timed, target: 100, sessionMinutes: 25),
  HabitTemplate(id: 'study', name: strings.study, iconKey: 'study', color: const Color(0xFF5E9BFF), taskType: HabitTaskType.timed, target: 60),
  HabitTemplate(id: 'code', name: strings.practiceCoding, iconKey: 'code', color: const Color(0xFF2EC4B6), taskType: HabitTaskType.timed, target: 30),
  HabitTemplate(id: 'stretch', name: strings.stretch, iconKey: 'stretch', color: const Color(0xFF7BD389), taskType: HabitTaskType.timed, target: 10),
  HabitTemplate(id: 'journal', name: strings.writeInMyJournal, iconKey: 'journal', color: const Color(0xFFD08A5B)),
  HabitTemplate(id: 'gratitude', name: strings.noteSomethingIAmGratefulFor, iconKey: 'gratitude', color: const Color(0xFFF2C037)),
  HabitTemplate(id: 'vitamins', name: strings.takeVitamins, iconKey: 'pill', color: const Color(0xFFFF8FB1)),
  HabitTemplate(id: 'medicine', name: strings.takeMedicine, iconKey: 'vaccine', color: const Color(0xFFE5383B), target: 2, unit: strings.doses),
  HabitTemplate(id: 'wake', name: strings.wakeUpEarly, iconKey: 'alarm', color: const Color(0xFFE9E36A)),
  HabitTemplate(id: 'tidy', name: strings.tidyUp, iconKey: 'clean', color: const Color(0xFF00B4D8)),
  HabitTemplate(id: 'nosugar', name: strings.noSugar, iconKey: 'sweets', color: const Color(0xFFFF4D6D), taskType: HabitTaskType.negative),
  HabitTemplate(id: 'nosmoke', name: strings.noSmoking, iconKey: 'no_smoking', color: const Color(0xFFE5383B), taskType: HabitTaskType.negative),
  HabitTemplate(id: 'scroll', name: strings.noEndlessScrolling, iconKey: 'screen_off', color: const Color(0xFF9AA7B8), taskType: HabitTaskType.negative),
];
