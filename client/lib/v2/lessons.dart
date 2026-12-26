import 'training.dart';

enum Motion {
  bench,
  incline,
  decline,
  machineChest,
  fly,
  deck,
  cableFly,
  press,
  machinePress,
  barPress,
  arnold,
  lateral,
  cableRaise,
  reverseFly,
  front,
  shrug,
  circles,
  pushdown,
  overhead,
  skull,
  curl,
  preacher,
  resisted,
  wrist,
  pulldown,
  widePull,
  row,
  supported,
  bentRow,
  singleRow,
  face,
  pullup,
  squat,
  airSquat,
  legPress,
  extension,
  lunge,
  reverseLunge,
  split,
  calf,
  seatedCalf,
  singleCalf,
  bentCalf,
  legCurl,
  deadlift,
  hinge,
  thrust,
  crunch,
  cableCrunch,
  legRaise,
  hanging,
  plank,
  twist,
  wheel,
  pushup,
  wall,
  inclinePush,
  wide,
  close,
  pike,
  tap,
  proneY,
  proneW,
  snow,
  wallTriceps,
  kneesTriceps,
  bug,
  bicycle,
  kick,
  hydrant,
  bridge,
  walkout,
  singleBridge,
}

class Lesson {
  final Motion motion;
  final String setup, action;
  final bool hammer;
  const Lesson(this.motion, this.setup, this.action, {this.hammer = false});
}

const lessons = <String, Lesson>{
  'bench press': Lesson(
    Motion.bench,
    'Lie on the bench with feet planted and wrists over elbows.',
    'Lower the bar toward your mid chest. Press it back up smoothly.',
  ),
  'incline dumbbell press': Lesson(
    Motion.incline,
    'Rest your back on the incline with a dumbbell at each shoulder.',
    'Press both weights up over your upper chest. Lower slowly.',
  ),
  'decline bench press': Lesson(
    Motion.decline,
    'Secure your legs on the decline bench and steady the bar over your chest.',
    'Lower toward your lower chest, then press straight up.',
  ),
  'chest press machine': Lesson(
    Motion.machineChest,
    'Sit against the pad with handles at chest height.',
    'Push forward without locking your elbows. Return under control.',
  ),
  'chest fly': Lesson(
    Motion.fly,
    'Lie back with the weights above your chest and elbows softly bent.',
    'Open your arms to shoulder level. Sweep the weights together.',
  ),
  'pec deck': Lesson(
    Motion.deck,
    'Sit tall with elbows on the pads at shoulder level.',
    'Bring your elbows together in front of your chest. Open slowly.',
  ),
  'cable fly': Lesson(
    Motion.cableFly,
    'Stand between the pulleys with one foot forward and elbows soft.',
    'Sweep the handles together in a wide arc. Control the return.',
  ),
  'machine shoulder press': Lesson(
    Motion.machinePress,
    'Sit against the back pad with handles just above your shoulders.',
    'Press overhead. Lower the handles slowly without shrugging.',
  ),
  'shoulder press': Lesson(
    Motion.press,
    'Stand tall with the weights level with your shoulders.',
    'Press up over your shoulders. Lower with your ribs steady.',
  ),
  'dumbbell shoulder press': Lesson(
    Motion.press,
    'Hold a dumbbell above each shoulder with wrists over elbows.',
    'Press the weights up and slightly inward. Lower smoothly.',
  ),
  'overhead press': Lesson(
    Motion.barPress,
    'Stand with the bar at your shoulders and brace your trunk.',
    'Move your chin back slightly. Press the bar overhead, then lower it.',
  ),
  'arnold press': Lesson(
    Motion.arnold,
    'Start with dumbbells near your chin, palms facing you.',
    'Open your elbows as you rotate your palms forward and press. Reverse slowly.',
  ),
  'dumbbell lateral raises': Lesson(
    Motion.lateral,
    'Hold dumbbells by your sides with a little bend in each elbow.',
    'Lift out to shoulder height. Lower slowly without swinging.',
  ),
  'lateral raises': Lesson(
    Motion.lateral,
    'Stand tall with relaxed shoulders and soft elbows.',
    'Lead with your elbows as you raise both arms out to the sides. Lower gently.',
  ),
  'cable lateral raise': Lesson(
    Motion.cableRaise,
    'Hold a low cable across your body with the outside hand.',
    'Raise your arm out to shoulder height. Lower smoothly and switch sides.',
  ),
  'reverse fly': Lesson(
    Motion.reverseFly,
    'Hinge at the hips with the weights below your shoulders.',
    'Spread both arms out to the sides. Pause and lower slowly.',
  ),
  'front raises': Lesson(
    Motion.front,
    'Hold the weights in front of your thighs and keep your torso still.',
    'Raise your arms forward to shoulder height. Lower slowly.',
  ),
  'shrugs': Lesson(
    Motion.shrug,
    'Stand tall with the weights at your sides and arms long.',
    'Lift both shoulders straight up. Pause and lower without rolling.',
  ),
  'arm circles': Lesson(
    Motion.circles,
    'Stand tall and extend both arms out to the sides.',
    'Draw small smooth circles from the shoulders. Reverse direction after a few turns.',
  ),
  'rope pushdown': Lesson(
    Motion.pushdown,
    'Face the high cable with your elbows tucked beside your ribs.',
    'Straighten your arms down and separate the rope ends. Bend your elbows to return.',
  ),
  'rope/bar pushdown': Lesson(
    Motion.pushdown,
    'Grip the high cable attachment and keep your upper arms still.',
    'Press down by extending your elbows. Let the handle rise slowly.',
  ),
  'overhead tricep extension': Lesson(
    Motion.overhead,
    'Hold one dumbbell overhead with both hands and ribs steady.',
    'Bend your elbows to lower it behind your head. Extend your arms again.',
  ),
  'skull crushers': Lesson(
    Motion.skull,
    'Lie on a bench holding the weight above your shoulders.',
    'Keep your upper arms still. Bend your elbows toward the top of your head, then extend.',
  ),
  'barbell curl': Lesson(
    Motion.curl,
    'Take an underhand grip on the bar and keep your elbows by your sides.',
    'Curl toward your shoulders. Lower without swinging your torso.',
  ),
  'ez bar curl': Lesson(
    Motion.curl,
    'Hold the angled grips with palms turned slightly inward.',
    'Bend your elbows to lift the bar. Keep wrists steady as you lower.',
  ),
  'dumbbell curl': Lesson(
    Motion.curl,
    'Hold a dumbbell in each hand with palms forward.',
    'Curl toward your shoulders with elbows tucked. Lower under control.',
  ),
  'hammer curl': Lesson(
    Motion.curl,
    'Hold the weights with palms facing each other.',
    'Keep thumbs up as you bend your elbows. Lower slowly.',
    hammer: true,
  ),
  'reverse grip curl': Lesson(
    Motion.curl,
    'Grip the bar with palms down and wrists straight.',
    'Curl the bar up with your elbows still. Return slowly.',
  ),
  'preacher biceps curl': Lesson(
    Motion.preacher,
    'Sit with upper arms supported on the pad and palms up.',
    'Curl the weight toward you. Lower slowly, keeping your arms on the pad.',
  ),
  'preacher hammer curl': Lesson(
    Motion.preacher,
    'Rest your upper arms on the pad with thumbs pointing up.',
    'Bend your elbows and lift. Lower slowly without locking your elbows.',
    hammer: true,
  ),
  'self-resisted curls': Lesson(
    Motion.resisted,
    'Place one hand against the opposite wrist with your elbow tucked.',
    'Curl against gentle resistance from the other hand. Lower and switch sides.',
  ),
  'self-resisted hammer curls': Lesson(
    Motion.resisted,
    'Keep your thumb up and hold the wrist with your other hand.',
    'Curl against light downward pressure. Return smoothly and switch arms.',
    hammer: true,
  ),
  'palm-up resisted curls': Lesson(
    Motion.resisted,
    'Turn your working palm up. Rest the other hand across it.',
    'Bend your elbow against gentle pressure. Return slowly and change sides.',
  ),
  'wrist twist': Lesson(
    Motion.wrist,
    'Bend your elbow to a right angle and keep it by your side.',
    'Rotate the forearm to turn your palm up, then down. Keep the wrist straight.',
  ),
  'lat pulldown': Lesson(
    Motion.pulldown,
    'Sit with thighs under the pad. Hold the bar just outside shoulder width.',
    'Draw your elbows down toward your sides. Guide the bar back up.',
  ),
  'wide grip lat pulldown': Lesson(
    Motion.widePull,
    'Take a wide grip and sit with your chest lifted.',
    'Pull toward the top of your chest. Let your arms straighten slowly.',
  ),
  'seated cable row': Lesson(
    Motion.row,
    'Sit tall facing the cable with knees slightly bent.',
    'Draw the handle toward your waist. Reach forward without rounding your back.',
  ),
  'chest supported row': Lesson(
    Motion.supported,
    'Rest your chest against an incline bench with weights hanging down.',
    'Drive your elbows back toward your hips. Lower the weights smoothly.',
  ),
  'barbell row': Lesson(
    Motion.bentRow,
    'Hinge forward with soft knees and hold the bar below your shoulders.',
    'Pull the bar toward your lower ribs. Lower without moving your torso.',
  ),
  'single arm dumbbell row': Lesson(
    Motion.singleRow,
    'Support one hand on a bench and hold a dumbbell in the other.',
    'Draw your elbow toward your hip. Lower slowly and switch sides.',
  ),
  'face pull': Lesson(
    Motion.face,
    'Stand facing a rope at eye level with arms extended.',
    'Pull the ends toward your temples with elbows wide. Return slowly.',
  ),
  'pull ups': Lesson(
    Motion.pullup,
    'Hang from the bar with hands just outside your shoulders.',
    'Draw your elbows down to raise your chin above the bar. Lower without swinging.',
  ),
  'squat': Lesson(
    Motion.squat,
    'Set the bar across your upper back and brace your trunk.',
    'Bend hips and knees together. Keep feet planted as you stand back up.',
  ),
  'bodyweight squats': Lesson(
    Motion.airSquat,
    'Stand with feet about shoulder width apart and reach forward.',
    'Sit back and down with knees tracking over your feet. Push through your feet to stand.',
  ),
  'wide stance leg press': Lesson(
    Motion.legPress,
    'Sit against the pad with feet wide on the platform and toes slightly out.',
    'Press the platform away without locking your knees. Bend slowly to return.',
  ),
  'leg extension': Lesson(
    Motion.extension,
    'Sit back with the roller above your ankles and knees aligned with the pivot.',
    'Straighten your knees and raise the roller. Lower slowly.',
  ),
  'weighted lunges': Lesson(
    Motion.lunge,
    'Stand tall with dumbbells by your sides.',
    'Step forward and bend both knees. Push through your front foot to return, then switch sides.',
  ),
  'reverse lunges': Lesson(
    Motion.reverseLunge,
    'Stand tall with your feet hip width apart.',
    'Step back and lower your rear knee. Drive through the front foot to stand and change sides.',
  ),
  'split squats': Lesson(
    Motion.split,
    'Start in a staggered stance with your back heel raised.',
    'Bend both knees and lower straight down. Stand up without moving your feet.',
  ),
  'calf raises': Lesson(
    Motion.calf,
    'Stand tall with your feet parallel. Use support if needed.',
    'Rise onto the balls of both feet. Pause, then lower your heels.',
  ),
  'seated calf raises': Lesson(
    Motion.seatedCalf,
    'Sit with knees bent and feet flat under your knees.',
    'Keep toes grounded. Lift your heels and lower slowly.',
  ),
  'single leg calf raises': Lesson(
    Motion.singleCalf,
    'Balance on one foot with support nearby.',
    'Rise onto the ball of that foot. Lower slowly and repeat on the other side.',
  ),
  'bent knee calf raises': Lesson(
    Motion.bentCalf,
    'Stand with a slight bend in your knees.',
    'Hold that knee angle as you lift your heels. Lower smoothly.',
  ),
  'leg curl': Lesson(
    Motion.legCurl,
    'Lie face down with the pad against the backs of your ankles.',
    'Keep hips down. Bend your knees to bring heels toward your hips, then lower.',
  ),
  'romanian deadlift': Lesson(
    Motion.deadlift,
    'Hold the bar close to your thighs with a slight knee bend.',
    'Send hips back as the bar follows your legs. Bring hips forward to stand.',
  ),
  'bodyweight good mornings': Lesson(
    Motion.hinge,
    'Stand with knees soft and hands at your chest.',
    'Push your hips back and tip forward with a long spine. Return to standing.',
  ),
  'hip thrust': Lesson(
    Motion.thrust,
    'Rest your upper back on a bench with feet flat and the padded bar across your hips.',
    'Raise your hips until your torso is level. Lower with control.',
  ),
  'glute bridge': Lesson(
    Motion.bridge,
    'Lie on your back with knees bent and feet planted.',
    'Lift your hips to line up shoulders, hips and knees. Lower gently.',
  ),
  'single leg bridges': Lesson(
    Motion.singleBridge,
    'Lie on your back with one foot planted and the other leg extended.',
    'Lift your hips while keeping them level. Lower slowly and switch legs.',
  ),
  'bridge walkouts': Lesson(
    Motion.walkout,
    'Start in a bridge with hips lifted.',
    'Take small alternating heel steps away from your body. Walk back while keeping your hips up.',
  ),
  'crunches': Lesson(
    Motion.crunch,
    'Lie back with knees bent and hands resting lightly near your ears.',
    'Curl your shoulders off the floor. Lower without pulling on your neck.',
  ),
  'cable crunch': Lesson(
    Motion.cableCrunch,
    'Kneel facing a high cable with the rope beside your head.',
    'Curl your ribs toward your hips. Return slowly with your hips still.',
  ),
  'leg raises': Lesson(
    Motion.legRaise,
    'Lie on your back with your arms by your sides.',
    'Lift both legs. Lower only as far as you can keep your lower back steady.',
  ),
  'hanging leg raises': Lesson(
    Motion.hanging,
    'Hang from the bar with your body still.',
    'Raise your legs in front of you. Lower slowly without swinging.',
  ),
  'plank': Lesson(
    Motion.plank,
    'Rest on your forearms with elbows under your shoulders.',
    'Hold a straight line from shoulders to heels. Keep breathing steadily.',
  ),
  'russian twist': Lesson(
    Motion.twist,
    'Sit with knees bent, heels down and hands together. Lean back slightly.',
    'Turn your chest and hands to one side. Come through center and turn the other way.',
  ),
  'ab wheel rollout': Lesson(
    Motion.wheel,
    'Kneel with hands on the wheel and brace your trunk.',
    'Roll forward only as far as you can keep your back steady. Pull the wheel back.',
  ),
  'push ups': Lesson(
    Motion.pushup,
    'Start in a high plank with hands just outside your shoulders.',
    'Lower your chest by bending your elbows. Press up with your body in one line.',
  ),
  'wide push ups': Lesson(
    Motion.wide,
    'Set your hands wider than shoulder width and brace your trunk.',
    'Lower your chest between your hands. Push the floor away to rise.',
  ),
  'close grip push ups': Lesson(
    Motion.close,
    'Start with hands close together under your chest.',
    'Keep elbows close as you lower. Press back up as one unit.',
  ),
  'incline push ups': Lesson(
    Motion.inclinePush,
    'Place both hands on a stable raised surface and step back.',
    'Bend your elbows to bring your chest toward the edge. Press away.',
  ),
  'wall push ups': Lesson(
    Motion.wall,
    'Stand facing the wall with palms at chest height.',
    'Lean in by bending your elbows. Keep your body straight as you push away.',
  ),
  'pike push ups': Lesson(
    Motion.pike,
    'Start on hands and feet with hips raised in an inverted V.',
    'Bend your elbows to lower your head toward the floor. Press back up.',
  ),
  'shoulder taps': Lesson(
    Motion.tap,
    'Start in a high plank with feet apart.',
    'Lift one hand to tap the opposite shoulder. Replace it and alternate without rocking.',
  ),
  'prone y raises': Lesson(
    Motion.proneY,
    'Lie face down with your arms reaching into a Y and thumbs up.',
    'Lift your arms slightly off the floor. Pause and lower with your neck relaxed.',
  ),
  'prone w raises': Lesson(
    Motion.proneW,
    'Lie face down and bend your elbows into a W.',
    'Draw your shoulder blades together and lift your arms slightly. Lower gently.',
  ),
  'reverse snow angels': Lesson(
    Motion.snow,
    'Lie face down and hover your arms next to your hips.',
    'Sweep your arms out and overhead in an arc. Reverse the sweep.',
  ),
  'wall triceps extensions': Lesson(
    Motion.wallTriceps,
    'Face the wall with hands near forehead height and step back.',
    'Bend your elbows toward the wall. Extend them to push your body back.',
  ),
  'kneeling triceps extensions': Lesson(
    Motion.kneesTriceps,
    'Start on your knees with your hands ahead of your shoulders.',
    'Lower both forearms toward the floor. Press through your palms to straighten your arms.',
  ),
  'dead bugs': Lesson(
    Motion.bug,
    'Lie on your back with arms up and knees bent over your hips.',
    'Extend one leg and the opposite arm. Return to center and switch sides.',
  ),
  'bicycle crunches': Lesson(
    Motion.bicycle,
    'Lie back with shoulders raised and hands lightly behind your head.',
    'Turn one shoulder toward the opposite knee while extending the other leg. Alternate sides.',
  ),
  'donkey kicks': Lesson(
    Motion.kick,
    'Start on hands and knees with your hips level.',
    'Keep your knee bent. Lift one heel toward the ceiling, then lower and switch sides.',
  ),
  'fire hydrants': Lesson(
    Motion.hydrant,
    'Start on all fours with hands under shoulders.',
    'Raise one bent knee out to the side without turning your hips. Lower and switch sides.',
  ),
};

Lesson? lessonFor(String name) {
  final key = name.trim().toLowerCase();
  return lessons[key == 'glute bridges' ? 'glute bridge' : key];
}

final demoNames = <String, String>{
  for (final groups in [exerciseLibrary, homeExercises])
    for (final names in groups.values)
      for (final name in names)
        if (name != 'Rest Day Log') name.toLowerCase(): name,
};
