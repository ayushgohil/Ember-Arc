import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../../theme/interaction_controller.dart';
import '../../theme/ember_design.dart';
import '../add_habit/add_habit_screen.dart';
import '../common/ember_motion.dart';
import '../home/home_screen.dart';
import '../home/quick_check_in_sheet.dart';
import '../library/habit_library_screen.dart';
import '../settings/settings_screen.dart';
import '../stats/insights_screen.dart';

/// The four main destinations share one root route. Secondary screens and
/// sheets still use the app's navigator, including its lock and transitions.
class MainNavigationShell extends ConsumerStatefulWidget {
  const MainNavigationShell({super.key});

  @override
  ConsumerState<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends ConsumerState<MainNavigationShell>
    with SingleTickerProviderStateMixin {
  int _selected = 0;
  final _visited = <int>{0};
  late final _fade = AnimationController(
    vsync: this,
    duration: EmberMotion.quick,
    value: 1,
  );
  // An independent primary controller and page storage per destination
  // prevent scroll positions from leaking between retained tabs.
  final _scrollControllers = List.generate(4, (_) => ScrollController());
  final _storage = List.generate(4, (_) => PageStorageBucket());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (EmberMotion.reduced(context)) _fade.value = 1;
  }

  void _select(int index) {
    if (_selected == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selected = index;
      _visited.add(index);
    });
    if (EmberMotion.reduced(context)) {
      _fade.value = 1;
    } else {
      // A brief fade of the incoming content, never two interactive copies.
      _fade.forward(from: .82);
    }
    EmberHaptics.selection(context);
  }

  @override
  void dispose() {
    _fade.dispose();
    for (final controller in _scrollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _page(int index, Widget page) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    final active = index == _selected;
    return TickerMode(
      enabled: active,
      child: HeroMode(
        enabled: active,
        child: ExcludeFocus(
          excluding: !active,
          child: FadeTransition(
            opacity: active ? _fade : const AlwaysStoppedAnimation<double>(1),
            child: PageStorage(
              bucket: _storage[index],
              child: PrimaryScrollController(
                controller: _scrollControllers[index],
                child: page,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaledLabel = MediaQuery.textScalerOf(context).scale(12);
    final navHeight = scaledLabel > 18 ? (72 + scaledLabel - 12).clamp(86.0, 108.0).toDouble() : 72.0;
    final reach = ref.watch(interactionPreferencesProvider.select((p) => p.reachableActions));
    final reachable = reach != ReachableActions.standard;
    final views = _selected == 0 && reachable ? ref.watch(habitViewsProvider).valueOrNull : null;
    final day = _selected == 0 && reachable ? ref.watch(todayProvider) : null;
    final add = FloatingActionButton(
      key: const Key('main-add-habit'),
      tooltip: strings.addAHabit,
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AddHabitScreen()),
      ),
      child: const Icon(Icons.add_rounded),
    );
    final quick = views == null || views.isEmpty || day == null
        ? null
        : FloatingActionButton(
            key: const Key('home-quick-check'),
            heroTag: null,
            tooltip: strings.quickCheckIn,
            backgroundColor: EmberColors.roles.primaryContainer,
            foregroundColor: EmberColors.roles.onPrimaryContainer,
            onPressed: () => showQuickCheckIn(context, day, views),
            child: const Icon(Icons.playlist_add_check_rounded),
          );
    return PopScope(
      // Back from a primary destination returns to Today; only a second
      // Back from Today is handed to Android. Pushed routes pop normally.
      canPop: _selected == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selected != 0) _select(0);
      },
      child: Scaffold(
        key: const Key('main-navigation-shell'),
        body: IndexedStack(
          index: _selected,
          children: [
            _page(0, const HomeScreen()),
            _page(1, const HabitLibraryScreen(mainTab: true)),
            _page(2, const _ProgressTab()),
            _page(3, const SettingsScreen()),
          ],
        ),
        floatingActionButtonLocation: reach == ReachableActions.left
            ? FloatingActionButtonLocation.startFloat : FloatingActionButtonLocation.endFloat,
        floatingActionButton: _selected >= 2
            ? null
            : quick == null
                ? add
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: reach == ReachableActions.left
                        ? [quick, const SizedBox(width: EmberSpace.sm), add]
                        : [add, const SizedBox(width: EmberSpace.sm), quick],
                  ),
        bottomNavigationBar: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: EmberColors.roles.divider)),
          ),
          child: NavigationBar(
            key: const Key('main-navigation-bar'),
            selectedIndex: _selected,
            onDestinationSelected: _select,
            height: navHeight,
            animationDuration: EmberMotion.duration(context, EmberMotion.quick),
            backgroundColor: EmberColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            indicatorColor: EmberColors.roles.primaryContainer,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              NavigationDestination(
                key: const Key('main-nav-today'),
                icon: const Icon(Icons.today_outlined),
                selectedIcon: const Icon(Icons.today_rounded),
                label: strings.today,
              ),
              NavigationDestination(
                key: const Key('main-nav-habits'),
                icon: const Icon(Icons.checklist_rounded),
                selectedIcon: const Icon(Icons.fact_check_rounded),
                label: strings.habits,
              ),
              NavigationDestination(
                key: const Key('main-nav-progress'),
                icon: const Icon(Icons.insights_outlined),
                selectedIcon: const Icon(Icons.insights_rounded),
                label: strings.navigationProgress,
              ),
              NavigationDestination(
                key: const Key('main-nav-settings'),
                icon: const Icon(Icons.settings_outlined),
                selectedIcon: const Icon(Icons.settings_rounded),
                label: strings.navigationSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Progress is about the real current day. The historical Insights shortcut
/// from Today still opens a separate, date- and category-specific report.
class _ProgressTab extends ConsumerWidget {
  const _ProgressTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dayStartProvider);
    final day = ref.watch(liveTodayViewsProvider.select((_) => currentDay()));
    return InsightsScreen(through: day, mainTab: true);
  }
}
