import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'lessons.dart';
import 'motion.dart';
import 'training.dart';
import 'ui.dart';

class ExerciseLibrary extends StatefulWidget {
  const ExerciseLibrary({super.key});
  @override
  State<ExerciseLibrary> createState() => _ExerciseLibraryState();
}

class _ExerciseLibraryState extends State<ExerciseLibrary> {
  String query = '', group = 'All';
  @override
  Widget build(BuildContext context) {
    final names =
        demoNames.values
            .where(
              (name) =>
                  name.toLowerCase().contains(query) &&
                  (group == 'All' ||
                      exercisesFor(
                        group,
                      ).any((n) => n.toLowerCase() == name.toLowerCase())),
            )
            .toList()
          ..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Learn exercises')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  fillColor: Colors.white,
                  hintText: 'Search exercises',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (s) =>
                    setState(() => query = s.trim().toLowerCase()),
              ),
              gap(8),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final g in [
                      'All',
                      ...exerciseLibrary.keys.where((g) => g != 'Rest'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          showCheckmark: false,
                          label: Text(g),
                          selected: g == group,
                          onSelected: (_) => setState(() => group = g),
                        ),
                      ),
                  ],
                ),
              ),
              gap(12),
              Align(
                alignment: Alignment.centerLeft,
                child: label('${names.length} demos · With voice guidance'),
              ),
              gap(8),
              Expanded(
                child: ListView.separated(
                  itemCount: names.length,
                  separatorBuilder: (_, _) => gap(8),
                  itemBuilder: (context, i) {
                    final name = names[i];
                    final home = homeExercises.values.any(
                      (v) =>
                          v.any((e) => e.toLowerCase() == name.toLowerCase()),
                    );
                    return panel([
                      rowLink(
                        Icons.play_arrow_rounded,
                        name,
                        home ? 'At home' : 'Gym',
                        () => open(context, DemoPlayer(name)),
                        color: home ? sky : lime,
                      ),
                    ], padding: 6);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DemoPlayer extends StatefulWidget {
  final String name;
  const DemoPlayer(this.name, {super.key});
  @override
  State<DemoPlayer> createState() => _DemoPlayerState();
}

class _DemoPlayerState extends State<DemoPlayer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Lesson lesson = lessonFor(widget.name)!;
  late final AnimationController clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4400),
  );
  final speech = FlutterTts();
  bool slow = false, muted = false, unavailable = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    clock.repeat();
    speech.setErrorHandler((_) {
      if (mounted) setState(() => unavailable = true);
    });
    narrate();
  }

  void stopVoice() {
    generation++;
    speech.stop().catchError((_) => 0);
  }

  Future<void> narrate() async {
    final active = ++generation;
    try {
      await speech.stop();
      if (!mounted || generation != active) return;
      await speech.setLanguage('en-US');
      await speech.setSpeechRate(0.45);
      if (!mounted || generation != active || muted) return;
      final result = await speech.speak(
        '${widget.name.replaceAll('/', ' or ')}. ${lesson.setup} ${lesson.action}',
      );
      if (mounted && generation == active) {
        setState(() => unavailable = result == 0);
      }
    } catch (_) {
      if (mounted && generation == active) setState(() => unavailable = true);
    }
  }

  void pause() {
    clock.stop();
    stopVoice();
    setState(() {});
  }

  void play() {
    clock.repeat();
    if (!muted) narrate();
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && clock.isAnimating) pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    stopVoice();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Movement guide')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (MediaQuery.sizeOf(context).height * .79).clamp(
              310.0,
              600.0,
            ),
          ),
          child: page([
            heading(widget.name, size: 26),
            gap(),
            panel(
              [
                RepaintBoundary(
                  child: AspectRatio(
                    aspectRatio: 360 / 266,
                    child: CustomPaint(painter: MotionPainter(lesson, clock)),
                  ),
                ),
                AnimatedBuilder(
                  animation: clock,
                  builder: (c, _) => LinearProgressIndicator(
                    value: clock.value,
                    color: lime,
                    backgroundColor: green,
                    minHeight: 3,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: clock.isAnimating ? 'Pause' : 'Play',
                      color: lime,
                      icon: Icon(
                        clock.isAnimating
                            ? Icons.pause_circle
                            : Icons.play_circle,
                        size: 33,
                      ),
                      onPressed: clock.isAnimating ? pause : play,
                    ),
                    IconButton(
                      tooltip: 'Replay',
                      color: Colors.white,
                      icon: const Icon(Icons.replay),
                      onPressed: () {
                        clock.value = 0;
                        play();
                      },
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        slow = !slow;
                        clock.duration = Duration(
                          milliseconds: slow ? 8800 : 4400,
                        );
                        if (clock.isAnimating) clock.repeat();
                      }),
                      child: Text(
                        slow ? '0.5×' : '1×',
                        style: type(16, Colors.white),
                      ),
                    ),
                    IconButton(
                      tooltip: muted ? 'Enable voice' : 'Mute voice',
                      color: Colors.white,
                      icon: Icon(
                        muted
                            ? Icons.volume_off_outlined
                            : Icons.volume_up_outlined,
                      ),
                      onPressed: () {
                        setState(() => muted = !muted);
                        if (muted) {
                          stopVoice();
                        } else if (clock.isAnimating) {
                          narrate();
                        }
                      },
                    ),
                  ],
                ),
                gap(4),
              ],
              color: ink,
              padding: 0,
            ),
            gap(),
            if (unavailable) ...[
              note(
                'Voice unavailable. Check that an English text-to-speech voice is installed, then tap Replay.',
              ),
              gap(),
            ],
            panel([
              label('01 · Set up'),
              gap(6),
              Text(lesson.setup, style: type(16)),
              gap(16),
              label('02 · Movement'),
              gap(6),
              Text(lesson.action, style: type(16)),
            ]),
            gap(),
            note(
              'This illustration shows the movement pattern. Ask a trainer to check your setup and form.',
            ),
          ]),
        ),
      ),
    ),
  );
}
