import 'dart:math';
import 'package:flutter/material.dart';
import 'lessons.dart';
import 'ui.dart';

Offset p(num x, num y) => Offset(x.toDouble(), y.toDouble());
Offset polar(num angle, num length) =>
    Offset.fromDirection(angle * pi / 180, length.toDouble());

// Find a bent joint between two anchors, keeping the two limb segments equal.
Offset bend(Offset a, Offset b, double length, [int side = 1]) {
  final v = b - a;
  return (a + b) / 2 +
      Offset.fromDirection(
        v.direction + side * pi / 2,
        sqrt(max(0, length * length - v.distanceSquared / 4)),
      );
}

class _Side {
  Offset hip, knee, foot, shoulder, elbow, hand;
  double shoe = 0;
  bool weight = false;
  _Side(this.hip, this.knee, this.foot, this.shoulder, this.elbow, this.hand);
  void arm(Offset e, Offset h) {
    elbow = e;
    hand = h;
  }

  void leg(Offset k, Offset f, [double angle = 0]) {
    knee = k;
    foot = f;
    shoe = angle;
  }

  void reach(Offset h, [int side = 1]) => arm(bend(shoulder, h, 33, side), h);
}

class MotionPainter extends CustomPainter {
  final Lesson lesson;
  final Animation<double> clock;
  const MotionPainter(this.lesson, this.clock) : super(repaint: clock);
  @override
  bool shouldRepaint(MotionPainter old) =>
      lesson != old.lesson || clock != old.clock;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 360, size.height / 266);
    _Studio(c, lesson.motion, clock.value, lesson.hammer).draw();
    c.restore();
  }
}

class _Studio {
  final Canvas c;
  final Motion m;
  final double phase;
  late final t = (1 - cos(phase * 2 * pi)) / 2;
  late final wave = sin(phase * 2 * pi);
  late final alt = wave * wave;
  final frame = const Color(0xff72978b),
      metal = const Color(0xffc1dcd4),
      plate = const Color(0xff254c46);
  final skin = const Color(0xffedab76), shadow = const Color(0xffb97252);
  final pants = const Color(0xff4f63a5), dark = const Color(0xff303e72);
  final hair = const Color(0xff202732);
  final bool hammer;
  _Studio(this.c, this.m, this.phase, this.hammer);
  void line(Offset a, Offset b, num w, Color color) => c.drawLine(
    a,
    b,
    Paint()
      ..strokeCap = StrokeCap.round
      ..color = color
      ..strokeWidth = w.toDouble(),
  );
  void dot(Offset a, double r, Color color) =>
      c.drawCircle(a, r, Paint()..color = color);
  void pad(Offset a, Offset b) {
    line(a, b, 16, frame);
    line(a, b, 11, plate);
  }

  void pulley(Offset anchor, Offset end) {
    line(anchor, p(anchor.dx, 238), 7, frame);
    line(anchor, end, 2, metal);
    dot(anchor, 7, metal);
    dot(anchor, 3, plate);
  }

  void disk(Offset o, [double radius = 16]) {
    dot(o, radius, metal);
    dot(o, radius - 2, plate);
    dot(o, 5, frame);
    dot(o, 2, lime);
  }

  void dumbbell(Offset o, [double angle = 0]) {
    final axis = polar(angle, 10), normal = polar(angle + 90, 7);
    line(o - axis, o + axis, 4, metal);
    for (final a in [o - axis, o + axis]) {
      line(a - normal, a + normal, 8, metal);
      line(a - normal, a + normal, 5, plate);
    }
  }

  void draw() {
    c.drawRect(
      const Rect.fromLTWH(0, 0, 360, 266),
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xff245649), ink],
          radius: .7,
        ).createShader(const Rect.fromLTWH(0, 0, 360, 266)),
    );
    for (int i = 30; i < 360; i += 50) {
      line(p(i, 30), p(i, 236), 1, Colors.white.withValues(alpha: .04));
    }
    // Floor routines benefit from a lower camera framing.
    if (const {
      Motion.legRaise,
      Motion.crunch,
      Motion.bicycle,
      Motion.bug,
      Motion.bridge,
      Motion.singleBridge,
      Motion.walkout,
      Motion.wheel,
      Motion.hydrant,
      Motion.kick,
      Motion.plank,
      Motion.pushup,
      Motion.wide,
      Motion.close,
      Motion.tap,
      Motion.kneesTriceps,
    }.contains(m)) {
      c.translate(-54, -128);
      c.scale(1.3);
    }
    if (const {
      Motion.proneY,
      Motion.proneW,
      Motion.snow,
      Motion.fly,
    }.contains(m)) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(112, 14, 136, 237),
          const Radius.circular(16),
        ),
        Paint()..color = green,
      );
    } else {
      line(p(18, 241), p(342, 241), 2, frame);
      c.drawOval(
        const Rect.fromLTWH(50, 233, 260, 15),
        Paint()..color = Colors.black26,
      );
    }
    var h = p(168, 146), s = p(168, 82), a = p(170, 231);
    var front = false, seat = false, lying = false, prone = false;
    Offset? barbell;
    final extras = <void Function()>[];
    void sit() {
      seat = true;
      h = p(155, 184);
      s = p(155, 120);
      line(p(151, 199), p(151, 237), 10, frame);
      pad(p(132, 200), p(193, 200));
    }

    void flatBench(double angle) {
      h = p(183, 173);
      s = h + polar(angle, 64);
      lying = true;
      line(p(116, 192 + s.dy - h.dy), p(116, 237), 8, frame);
      line(p(204, 190), p(204, 237), 8, frame);
      pad(s + polar(angle, 31) + p(0, 19), h + p(24, 19));
    }

    switch (m) {
      case Motion.bench:
      case Motion.skull:
        flatBench(180);
      case Motion.incline:
        flatBench(212);
      case Motion.decline:
        flatBench(164);
      case Motion.machineChest:
      case Motion.extension:
      case Motion.seatedCalf:
      case Motion.preacher:
        sit();
        if (m != Motion.preacher) pad(p(136, 114), p(136, 189));
        if (m == Motion.preacher) pad(p(162, 136), p(197, 163));
        if (m == Motion.seatedCalf) {
          h -= p(0, 12 * t);
          s -= p(0, 12 * t);
        }
      case Motion.deck:
      case Motion.machinePress:
      case Motion.pulldown:
      case Motion.widePull:
        sit();
        front = true;
        h = p(180, 184);
        s = p(180, 120);
        pad(p(155, 200), p(205, 200));
        line(p(192, 199), p(192, 237), 10, frame);
        if (m == Motion.pulldown || m == Motion.widePull) {
          final y = 54 + 66 * t, w = m == Motion.widePull ? 65 : 43;
          line(p(180, 15), p(180, y), 2, metal);
          dot(p(180, 15), 7, frame);
          line(p(173 - w, y), p(187 + w, y), 5, metal);
        }
      case Motion.fly:
      case Motion.cableFly:
      case Motion.lateral:
      case Motion.cableRaise:
      case Motion.press:
      case Motion.arnold:
      case Motion.barPress:
      case Motion.shrug:
      case Motion.circles:
      case Motion.reverseFly:
        front = true;
        h = p(180, 146);
        s = p(180, 82);
        if (m == Motion.fly) {
          h = p(180, 160);
          s = p(180, 96);
          pad(p(180, 58), p(180, 175));
        }
        if (m == Motion.reverseFly) {
          h = p(180, 154);
          s = p(180, 124);
        }
        if (m == Motion.shrug) s -= p(0, 9 * t);
      case Motion.pullup:
        front = true;
        s = p(180, 90 - 56 * t);
        h = s + p(0, 64);
        line(p(98, 24), p(262, 24), 6, metal);
      case Motion.hanging:
        s = p(152, 86);
        h = s + p(0, 64);
        line(p(105, 20), p(210, 20), 6, metal);
      case Motion.squat:
      case Motion.airSquat:
        h = p(170 - 28 * t, 146 + 39 * t);
        s = h + polar(-90 + 29 * t, 64);
        if (m == Motion.squat) barbell = s - p(6, 1);
      case Motion.lunge:
      case Motion.reverseLunge:
      case Motion.split:
        final step = m == Motion.split ? 1.0 : min(1.0, t * 2.5);
        final down = m == Motion.split ? t : max(0.0, (t - .4) / .6);
        h = p(
          170 + (m == Motion.reverseLunge ? -33 : 33) * step,
          146 + 12 * step + 29 * down,
        );
        s = h + p(5, -64);
      case Motion.calf:
      case Motion.singleCalf:
      case Motion.bentCalf:
        final bent = m == Motion.bentCalf;
        h = p(bent ? 159 : 168, (bent ? 154 : 146) - 12 * t);
        s = h + p(bent ? 8 : 0, -64);
        a = p(170, 231 - 12 * t);
      case Motion.deadlift:
      case Motion.hinge:
      case Motion.bentRow:
      case Motion.singleRow:
      case Motion.supported:
        final lean = m == Motion.deadlift || m == Motion.hinge ? t : 1.0;
        h = p(169 - 24 * lean, 146 + 10 * lean);
        s = h + polar(-90 + (m == Motion.singleRow ? 76 : 60) * lean, 64);
        if (m == Motion.singleRow) {
          pad(p(226, 217), p(271, 217));
          line(p(249, 220), p(249, 237), 9, frame);
        }
        if (m == Motion.supported) {
          pad(h + p(19, 8), s + p(10, 14));
          line(p(193, 151), p(193, 237), 9, frame);
        }
      case Motion.row:
        h = p(120, 206);
        s = h + p(0, -64);
        pad(p(96, 223), p(149, 223));
        line(p(124, 225), p(124, 237), 10, frame);
      case Motion.legPress:
        h = p(149, 188);
        s = h + polar(-125, 64);
        pad(p(91, 131), p(139, 202));
        pad(p(134, 202), p(177, 202));
        a = h + polar(-25, 51 + 34 * t);
        line(p(133, 230), p(275, 164), 8, frame);
        pad(a + p(2, -28), a + p(26, 23));
      case Motion.legCurl:
        h = p(184, 171);
        s = p(248, 171);
        prone = true;
        pad(p(134, 188), p(276, 188));
        for (final x in [152, 256]) {
          line(p(x, 194), p(x, 236), 9, frame);
        }
      case Motion.thrust:
      case Motion.singleBridge:
      case Motion.bridge:
      case Motion.walkout:
        final high = m == Motion.thrust;
        final lift = m == Motion.walkout ? 1.0 : t;
        s = p(108, high ? 172 : 223);
        h = s + polar(high ? 42 * (1 - lift) : -31 * lift, 64);
        a = p(213, 231);
        if (high) {
          pad(p(61, 190), p(111, 190));
          line(p(81, 191), p(81, 236), 11, frame);
          barbell = h - p(0, 11);
        }
      case Motion.crunch:
      case Motion.legRaise:
      case Motion.bug:
      case Motion.bicycle:
        h = p(174, 226);
        s =
            h +
            polar(
              180 +
                  (m == Motion.crunch
                      ? 29 * t
                      : m == Motion.bicycle
                      ? 23
                      : 0),
              64,
            );
        a = p(235, 231);
      case Motion.twist:
        h = p(180, 215);
        s = p(180 + 15 * wave, 153);
        front = true;
      case Motion.cableCrunch:
        h = p(150, 186);
        s = h + polar(-76 + 64 * t, 64 - 11 * t);
      case Motion.wheel:
        h = p(129 + 29 * t, 191 + 23 * t);
        s = h + polar(-44 + 35 * t, 64);
      case Motion.kick:
      case Motion.hydrant:
        h = p(146, 169);
        s = p(210, 169);
      case Motion.wall:
      case Motion.wallTriceps:
        a = p(124, 231);
        h = a + polar(-72 + 10 * t, 86);
        s = h + polar(-72 + 10 * t, 64);
        pad(p(240, 32), p(240, 233));
      case Motion.pushup:
      case Motion.wide:
      case Motion.close:
      case Motion.inclinePush:
      case Motion.tap:
      case Motion.plank:
      case Motion.kneesTriceps:
        a = p(88, 221);
        final incline = m == Motion.inclinePush;
        final angle = incline
            ? -49 + 19 * t
            : m == Motion.plank
            ? -9 + .6 * wave
            : m == Motion.tap
            ? -21
            : -21 + 17 * t;
        h = a + polar(angle, 86);
        s = h + polar(angle, 64);
        if (incline) {
          pad(p(186, 180), p(259, 180));
          line(p(221, 182), p(221, 238), 10, frame);
        }
        if (m == Motion.kneesTriceps) {
          h = p(164, 227) + polar(-35 + 21 * t, 43);
          s = h + polar(-35 + 21 * t, 64);
        }
      case Motion.pike:
        a = p(108, 221);
        h = a + polar(-60 + 5 * t, 86);
        s = h + polar(17 + 25 * t, 64);
      case Motion.proneY:
      case Motion.proneW:
      case Motion.snow:
        front = true;
        prone = true;
        h = p(180, 154);
        s = p(180, 90);
      case Motion.overhead:
      case Motion.curl:
      case Motion.resisted:
      case Motion.wrist:
      case Motion.pushdown:
      case Motion.front:
      case Motion.face:
        break;
    }
    final sides = <_Side>[];
    for (final sign in [-1, 1]) {
      final d = sign.toDouble();
      final near = sign == 1;
      final hip = h + p((front ? 10 : 5) * d, 0);
      final sh = s + p((front ? 20 : 5) * d, 0);
      final foot = front ? p(180 + 26 * d, 231) : a + p(8 * d, 0);
      final leg = _Side(
        hip,
        bend(hip, foot, 44, -1),
        foot,
        sh,
        sh + p(0, 33),
        sh + p(0, 66),
      );
      sides.add(leg);
      if (front || (hip - foot).distance >= 84) leg.leg((hip + foot) / 2, foot);
      if (lying || seat) {
        if (front) {
          leg.leg(p(180 + 32 * d, 187), p(180 + 33 * d, 231));
        } else {
          leg.leg(hip + p(43, 0), hip + p(46, 231 - h.dy));
        }
      }
      switch (m) {
        case Motion.bench:
        case Motion.decline:
        case Motion.incline:
          final hand = sh + p(6 + 8 * (1 - t), -34 - 31 * t);
          leg.reach(hand, 1);
          if (near && m != Motion.incline) barbell = hand;
          leg.weight = m == Motion.incline;
        case Motion.skull:
        case Motion.overhead:
          final e = sh + p(0, -32);
          final hand = e + polar(-90 - (m == Motion.skull ? 100 : 115) * t, 32);
          leg.arm(e, hand);
          leg.weight = near;
        case Motion.machineChest:
          leg.reach(sh + p(28 + 37 * t, 6));
          line(p(131, 55), leg.hand, 5, frame);
        case Motion.fly:
        case Motion.deck:
        case Motion.cableFly:
        case Motion.reverseFly:
          final open = m == Motion.reverseFly ? t : 1 - t;
          final width = (m == Motion.deck ? 47 : 71) * open;
          final hand = p(
            sh.dx + d * (width - 12),
            sh.dy +
                (m == Motion.reverseFly
                    ? 57 * (1 - t)
                    : m == Motion.deck
                    ? -26
                    : 12 * (1 - open)),
          );
          leg.arm(
            p(
              sh.dx + d * (width * .5 - 4),
              sh.dy + (m == Motion.reverseFly ? 31 * (1 - t) : 6),
            ),
            hand,
          );
          if (m == Motion.cableFly) pulley(p(180 + 139 * d, 69), hand);
          if (m == Motion.deck) pad(leg.elbow, leg.hand);
          leg.weight = m == Motion.fly || m == Motion.reverseFly;
        case Motion.press:
        case Motion.barPress:
        case Motion.machinePress:
        case Motion.arnold:
          final x = m == Motion.arnold
              ? (-10 + 38 * sin(pi * t) + 15 * t)
              : 30 - 24 * t;
          final hand = sh + p(x * d, -23 - 42 * t);
          leg.reach(hand, sign);
          if (m == Motion.arnold) {
            leg.elbow = Offset.lerp(
              sh + p(-8 * d, 21),
              leg.elbow,
              min(1, t * 3),
            )!;
          }
          if (m == Motion.barPress && near) {
            line(p(118, hand.dy), p(242, hand.dy), 6, metal);
          }
          if (m == Motion.machinePress) {
            line(p(sh.dx + 63 * d, 145), hand, 6, frame);
          }
          leg.weight = m == Motion.press || m == Motion.arnold;
        case Motion.lateral:
        case Motion.cableRaise:
        case Motion.circles:
          if (!near && m == Motion.cableRaise) break;
          final angle = m == Motion.circles
              ? 10 * wave
              : (m == Motion.cableRaise ? 106 : 82) * (1 - t);
          final e =
              sh +
              p(d * 33 * cos(angle * pi / 180), 33 * sin(angle * pi / 180));
          leg.arm(
            e,
            e +
                p(
                  d * 32 * cos((angle + 5) * pi / 180),
                  32 * sin((angle + 5) * pi / 180),
                ),
          );
          if (m == Motion.cableRaise) pulley(p(93, 228), leg.hand);
          leg.weight = m == Motion.lateral;
        case Motion.front:
        case Motion.shrug:
          final dir = m == Motion.front ? 86 - 86 * t : 88;
          leg.arm(sh + polar(dir, 33), sh + polar(dir, 66));
          leg.weight = true;
        case Motion.curl:
        case Motion.preacher:
        case Motion.resisted:
        case Motion.wrist:
        case Motion.pushdown:
          final e = sh + (m == Motion.preacher ? p(23, 24) : p(3, 33));
          final angle = switch (m) {
            Motion.pushdown => -13 + 95 * t,
            Motion.wrist => 0.0,
            Motion.preacher => 40 - 131 * t,
            _ => 80 - 146 * t,
          };
          leg.arm(e, e + polar(angle, 33));
          if (m == Motion.pushdown) pulley(p(272, 25), leg.hand);
          if (m == Motion.wrist && near) {
            extras.add(() => dumbbell(leg.hand, 180 * t));
          }
          leg.weight = m == Motion.curl || m == Motion.preacher;
        case Motion.pulldown:
        case Motion.widePull:
        case Motion.pullup:
          final width = m == Motion.widePull
              ? 65
              : m == Motion.pullup
              ? 48
              : 43;
          final hand = p(
            180 + width * d,
            m == Motion.pullup ? 24 : 54 + 66 * t,
          );
          leg.reach(hand, sign);
          if (m == Motion.pullup) {
            leg.leg(hip + p(12 * d, 42), hip + p(5 * d, 82));
          }
        case Motion.row:
        case Motion.face:
          final hand =
              sh + p(64 - 47 * t, m == Motion.row ? 13 + 8 * t : -10 - 13 * t);
          leg.reach(hand);
          pulley(p(278, m == Motion.row ? 160 : 58), hand);
          if (m == Motion.row) leg.leg(hip + p(42, -7), hip + p(81, 12), -65);
        case Motion.supported:
        case Motion.bentRow:
        case Motion.singleRow:
          leg.reach(sh + p(-25 * t, 66 - 27 * t));
          if (!near && m == Motion.singleRow) {
            leg.reach(p(236, 205), -1);
          } else if (m == Motion.bentRow) {
            barbell = leg.hand;
          } else {
            leg.weight = true;
          }
        case Motion.squat:
        case Motion.airSquat:
        case Motion.hinge:
          if (m == Motion.airSquat) {
            leg.reach(sh + p(65, 5));
          } else {
            leg.arm(sh + p(12, 30), sh + p(m == Motion.hinge ? 13 : 1, 3));
          }
        case Motion.legPress:
          leg.leg(bend(hip, foot, 44, -1), foot, -25);
        case Motion.extension:
          leg.foot = leg.knee + polar(88 - 85 * t, 45);
          leg.shoe = -85 * t;
          if (near) extras.add(() => disk(leg.foot - p(0, 6), 11));
        case Motion.lunge:
        case Motion.reverseLunge:
        case Motion.split:
          final step = m == Motion.split ? 1.0 : min(1.0, t * 2.5);
          final f = p(
            170 +
                (near ? 1 : -1) * 4 +
                (m == Motion.reverseLunge
                        ? (near ? 0 : -74)
                        : (near ? 74 : 0)) *
                    step,
            near ? 231 : 231 - 12 * step,
          );
          leg.leg(bend(hip, f, 44, -1), f, near ? 0 : 43 * step);
          leg.weight = m == Motion.lunge;
          if (!leg.weight) leg.arm(sh + p(8, 31), sh + p(24, 5));
        case Motion.calf:
        case Motion.bentCalf:
        case Motion.seatedCalf:
        case Motion.singleCalf:
          if (m == Motion.seatedCalf) {
            leg.foot -= p(0, 12 * t);
            leg.reach(leg.knee - p(0, 6));
          }
          leg.shoe = 39 * t;
          if (!near && m == Motion.singleCalf) {
            leg.leg(hip + p(10, 42), hip + p(-26, 64));
          }
        case Motion.legCurl:
          leg.leg(
            hip - p(43, 0),
            hip - p(43, 0) + polar(180 + 102 * t, 43),
            80 + 102 * t,
          );
          leg.reach(sh + p(39, 26));
          if (near) extras.add(() => disk(leg.foot, 11));
        case Motion.deadlift:
          leg.reach(sh + p(9 - 15 * t, 65));
          if (near) barbell = leg.hand;
        case Motion.thrust:
        case Motion.bridge:
        case Motion.walkout:
        case Motion.singleBridge:
          final stepIndex = (t * 4).clamp(0.0, 4.0);
          final stride = near
              ? ((stepIndex).clamp(0.0, 1.0) + (stepIndex - 2).clamp(0.0, 1.0))
              : ((stepIndex - 1).clamp(0.0, 1.0) +
                    (stepIndex - 3).clamp(0.0, 1.0));
          final f = foot + p(m == Motion.walkout ? 12 * stride : 0, 0);
          leg.leg(bend(hip, f, 44, -1), f);
          if (m == Motion.singleBridge && near) {
            leg.leg(hip + polar(-32, 43), hip + polar(-32, 86), -64);
          }
          leg.reach(m == Motion.thrust ? h - p(0, 12) : sh + p(65, 6), -1);
        case Motion.crunch:
        case Motion.bicycle:
          leg.arm(sh + p(18, -26), sh + p(-12, -15));
          if (m == Motion.bicycle) {
            final k = hip + polar(-55 - 58 * d * wave, 43);
            leg.leg(k, k + polar(13 + 22 * d * wave, 43), -50);
            leg.elbow += p(-13 * d * wave, 0);
          }
        case Motion.legRaise:
        case Motion.hanging:
          final angle = m == Motion.hanging ? 90 - 86 * t : -8 - 76 * t;
          leg.leg(hip + polar(angle, 43), hip + polar(angle, 86), angle - 68);
          if (m == Motion.hanging) {
            leg.reach(sh + p(0, -66));
          } else {
            leg.reach(sh + p(65, 5), -1);
          }
        case Motion.twist:
          leg.leg(p(180 + 39 * d, 183), p(180 + 55 * d, 231));
          leg.arm(sh + p(13 * d + 20 * wave, 29), p(180 + 56 * wave, 191));
        case Motion.cableCrunch:
          leg.leg(hip + p(6, 44), hip + p(-37, 45), 175);
          leg.arm(sh + polar(9 + 65 * t, 32), sh + polar(-65 + 65 * t, 14));
          pulley(p(261, 31), leg.hand);
        case Motion.wheel:
          leg.leg(p(129 + 4 * d, 230), p(87 + 4 * d, 227), 165);
          leg.reach(p(sh.dx + sqrt(max(0, 4356 - pow(223 - sh.dy, 2))), 223));
          if (near) extras.add(() => disk(leg.hand, 17));
        case Motion.pushup:
        case Motion.inclinePush:
        case Motion.wide:
        case Motion.close:
        case Motion.plank:
        case Motion.tap:
        case Motion.pike:
        case Motion.kneesTriceps:
          leg.leg((hip + foot) / 2, foot, 72);
          final spread = m == Motion.wide
              ? 20
              : m == Motion.close
              ? 2
              : 9;
          leg.reach(p(228 + spread * d, 234));
          if (m == Motion.pike) leg.reach(p(213 + 6 * d, 234));
          if (m == Motion.inclinePush) leg.reach(p(215 + 7 * d, 166));
          if (m == Motion.plank) leg.arm(sh + p(0, 32), p(sh.dx + 33, 232));
          if (m == Motion.kneesTriceps) {
            leg.leg(p(164 + 4 * d, 231), p(121 + 4 * d, 225), 160);
            leg.reach(p(284 + 4 * d, 234));
          }
          if (m == Motion.tap && d * wave > 0) {
            leg.reach(Offset.lerp(leg.hand, s - p(7 * d, 0), alt)!);
          }
        case Motion.wall:
        case Motion.wallTriceps:
          if (m == Motion.wallTriceps) {
            leg.reach(p(227, 68));
          } else {
            leg.reach(p(227, 104));
          }
        case Motion.proneY:
        case Motion.proneW:
        case Motion.snow:
          final angle = m == Motion.snow ? 78 - 136 * t : -58;
          final v = p(d * cos(angle * pi / 180), sin(angle * pi / 180));
          leg.arm(sh + v * 33, sh + v * 65);
          if (m == Motion.proneW) {
            leg.arm(sh + p(30 * d, 15), sh + p(46 * d, -14));
          }
          if (m != Motion.snow) {
            leg.elbow += p(d * 4 * t, -7 * t);
            leg.hand += p(d * 6 * t, -12 * t);
            line(sh, leg.elbow + p(0, 13 * t), 12, Colors.black26);
            line(
              leg.elbow + p(0, 13 * t),
              leg.hand + p(0, 15 * t),
              9,
              Colors.black26,
            );
          }
        case Motion.bug:
          final k = hip + polar(-90 + 78 * max(0, d * wave) * alt, 43);
          leg.leg(k, k + polar(-5 - 9 * max(0, d * wave), 43), -60);
          final dir = -90 - 82 * max(0, -d * wave) * alt;
          leg.arm(sh + polar(dir, 33), sh + polar(dir, 66));
        case Motion.kick:
        case Motion.hydrant:
          final angle = 90 + (near ? (m == Motion.kick ? 92 : 52) * t : 0);
          final k = hip + polar(angle, 43);
          leg.leg(k, k + polar(angle + 90, 43), angle + 40);
          if (m == Motion.hydrant && near) {
            final knee = hip + p(29 * t, 43 - 38 * t);
            leg.leg(knee, knee + p(-43, 10 * t), 160);
          }
      }
    }
    if (m == Motion.resisted) sides.first.reach(sides.last.hand - p(0, 6));
    if (m == Motion.plank) {
      sides.first.elbow = p(s.dx - 5, 232);
      sides.last.elbow = p(s.dx + 5, 232);
    }
    paintPerson(h, s, sides, front, prone);
    if (barbell != null) disk(barbell);
    for (final extra in extras) {
      extra();
    }
  }

  void paintPerson(
    Offset hip,
    Offset shoulder,
    List<_Side> sides,
    bool front,
    bool prone,
  ) {
    final axis = shoulder - hip;
    final up = Offset.fromDirection(axis.direction);
    final across = Offset(-up.dy, up.dx);
    void limb(Offset start, Offset end, double a, double b, Color color) {
      final v = Offset.fromDirection((end - start).direction + pi / 2);
      final brush = Paint()..color = color;
      c.drawPath(
        Path()..addPolygon([
          start + v * a,
          end + v * b,
          end - v * b,
          start - v * a,
        ], true),
        brush,
      );
      dot(start, a, color);
      dot(end, b, color);
    }

    void legs(_Side l, bool near) {
      final color = near || front ? skin : shadow;
      limb(l.hip, l.knee, 11, 7, color);
      limb(l.knee, l.foot, 7.2, 4.5, color);
      limb(
        l.hip,
        Offset.lerp(l.hip, l.knee, .61)!,
        14,
        10,
        near || front ? pants : dark,
      );
      line(l.foot, Offset.lerp(l.foot, l.knee, .22)!, 10, haze);
      c.save();
      c.translate(l.foot.dx, l.foot.dy);
      c.rotate(l.shoe * pi / 180);
      final face = front ? (near ? 1 : -1) : 1;
      c.scale(face.toDouble(), 1);
      line(p(-3, 2), p(12, 4), 11, dark);
      line(p(-6, 8), p(16, 8), 3, Colors.white);
      line(p(1, 3), p(8, 1), 2, lime);
      c.restore();
    }

    void arm(_Side l, bool near) {
      final color = near || front ? skin : shadow;
      limb(l.shoulder, l.elbow, 8.5, 6.2, color);
      limb(l.elbow, l.hand, 6.8, 4.4, color);
      line(
        l.shoulder,
        Offset.lerp(l.shoulder, l.elbow, .27)!,
        18,
        near || front ? lime : green,
      );
      line(
        Offset.lerp(l.elbow, l.hand, .74)!,
        Offset.lerp(l.elbow, l.hand, .86)!,
        10,
        dark,
      );
      dot(l.hand, 6, color);
      if (l.weight) {
        if ((m == Motion.curl || m == Motion.preacher) && !hammer) {
          disk(l.hand, 10);
        } else {
          dumbbell(
            l.hand,
            hammer
                ? 90
                : m == Motion.arnold
                ? 180 * t
                : 0,
          );
        }
      }
    }

    legs(sides.first, false);
    if (!front) arm(sides.first, false);
    legs(sides.last, true);
    limb(hip, shoulder, front ? 17 : 14, front ? 22 : 16, lime);
    line(hip, hip + up * 5, front ? 36 : 29, pants);
    line(hip + up * 8, shoulder + up * 2, front ? 32 : 25, lime);
    line(
      hip + up * 13 - across * 10,
      shoulder - up * 10 - across * 13,
      3,
      green.withValues(alpha: .38),
    );
    line(
      shoulder - up * 10 + across * 4,
      shoulder - up * 8 + across * 10,
      3,
      ink,
    );
    final supportedHead = const {
      Motion.bridge,
      Motion.walkout,
      Motion.singleBridge,
      Motion.thrust,
    }.contains(m);
    final head = supportedHead
        ? shoulder - p(26, 3)
        : shoulder + up * 26 + across * (front ? 0 : 4);
    line(shoulder + up * 7, head, 14, shadow);
    c.save();
    c.translate(head.dx, head.dy);
    c.rotate(supportedHead ? -pi / 2 : axis.direction + pi / 2);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-12, -14, 24, 29),
        const Radius.circular(10),
      ),
      Paint()..color = skin,
    );
    if (!prone) {
      if (!front) {
        line(p(10, 0), p(13, 4), 4, skin);
        dot(p(-2, 2), 3, shadow);
      }
      for (final x in front ? [-5, 5] : [8]) {
        dot(p(x, 0), 1.35, hair);
        line(p(x - 2, -3), p(x + 1, -3), 1.5, hair);
      }
      line(p(front ? -3 : 7, 8), p(front ? 3 : 10, 8), 1.4, shadow);
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-13, -17, 26, prone ? 30 : 13),
        const Radius.circular(7),
      ),
      Paint()..color = hair,
    );
    dot(p(-9, -6), 5, hair);
    dot(p(7, -13), 6, hair);
    dot(p(-2, -14), 6, hair);
    if (!front) line(p(-12, -6), p(-10, 4), 5, hair);
    line(p(-12, -6), p(11, -6), 2.5, sky);
    c.restore();
    if (front) arm(sides.first, false);
    arm(sides.last, true);
  }
}
