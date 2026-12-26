import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/notification_service.dart';
import '../v2/coach.dart';
import '../v2/journal.dart';
import '../v2/meals.dart';
import '../v2/progress.dart';
import '../v2/today.dart';
import '../v2/ui.dart';
import 'workout.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});
  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  late final Journal j;
  DateTime? lastBack;
  Timer? midnight;
  void scheduleDayChange() {
    midnight?.cancel();
    final now = j.now;
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    midnight = Timer(tomorrow.difference(now), () {
      if (!mounted) return;
      j.emit();
      scheduleDayChange();
    });
  }

  int index = 0;
  bool failed = false;
  final visited = {0};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final user = FirebaseAuth.instance.currentUser!;
    j = Journal(user.uid)..name = user.displayName ?? '';
    scheduleDayChange();
    start();
  }

  Future<void> start() async {
    try {
      await j.init(
        restoreReminder: (hours) => NotificationService.instance
            .restoreWaterReminder(hours)
            .catchError((_) {}),
      );
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    midnight?.cancel();
    j.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && j.ready) {
      scheduleDayChange();
      j.refresh();
    }
  }

  void go(int i) {
    if (!mounted) return;
    setState(() {
      index = i;
      visited.add(i);
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) return;
      if (index != 0) {
        go(0);
        return;
      }
      if (lastBack != null &&
          DateTime.now().difference(lastBack!) < const Duration(seconds: 2)) {
        SystemNavigator.pop();
        return;
      }
      lastBack = DateTime.now();
      toast(context, 'Press back again to exit');
    },
    child: ListenableBuilder(
      listenable: j,
      builder: (context, _) {
        final screens = [
          Today(j, go),
          WorkoutScreen(
            history: j.workouts,
            changed: j.refresh,
            coach: () => go(4),
          ),
          Meals(j),
          Progress(j),
          Coach(j, go),
        ];
        if (!j.ready) {
          return Scaffold(
            body: Center(
              child: failed
                  ? actionButton('Retry loading journal', Icons.refresh, start)
                  : brand(),
            ),
          );
        }
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 660),
                child: Column(
                  children: [
                    if (j.busy) const LinearProgressIndicator(minHeight: 2),
                    Expanded(
                      child: IndexedStack(
                        index: index,
                        children: [
                          for (int i = 0; i < screens.length; i++)
                            TickerMode(
                              enabled: i == index,
                              child: visited.contains(i)
                                  ? screens[i]
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          bottomNavigationBar: FitTabs(index, go),
        );
      },
    ),
  );
}

class FitTabs extends StatelessWidget {
  final int index;
  final ValueChanged<int> go;
  const FitTabs(this.index, this.go, {super.key});
  @override
  Widget build(BuildContext context) => NavigationBarTheme(
    data: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: lime,
      height: 70,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => type(11, s.contains(WidgetState.selected) ? ink : muted),
      ),
    ),
    child: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: go,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.fitness_center_rounded),
          label: 'Train',
        ),
        NavigationDestination(
          icon: Icon(Icons.restaurant_rounded),
          label: 'Meals',
        ),
        NavigationDestination(
          icon: Icon(Icons.insights_rounded),
          label: 'Progress',
        ),
        NavigationDestination(
          icon: Icon(Icons.auto_awesome_outlined),
          selectedIcon: Icon(Icons.auto_awesome),
          label: 'Coach',
        ),
      ],
    ),
  );
}
