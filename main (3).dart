import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'step_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  runApp(const App());
}

/// ---- Plan data (edit freely) ----
final planStart = DateTime(2026, 12, 14);
const planMonths = 3;
class E { final String n, reps; final int sets, rest; const E(this.n, this.sets, this.reps, this.rest); }
const lib = {
  'jj': E('Jumping jacks', 3, '30', 40), 'sq': E('Bodyweight squats', 3, '15', 45),
  'lg': E('Reverse lunges', 3, '10 each leg', 45), 'gb': E('Glute bridge', 3, '15', 40),
  'pu': E('Push-ups (knees is fine)', 3, '10', 45), 'mc': E('Mountain climbers', 3, '20', 40),
  'bc': E('Bicycle crunches', 3, '16', 40), 'pl': E('Plank', 3, '30 sec', 40),
  'lr': E('Lying leg raises', 3, '12', 40), 'hk': E('High knees', 3, '30 sec', 40),
};
const lower = ('Lower body + core', ['sq', 'lg', 'gb', 'pl', 'lr']);
const upper = ('Upper body + core', ['pu', 'mc', 'bc', 'pl', 'jj']);
const cardio = ('Cardio burn + core', ['jj', 'hk', 'mc', 'bc', 'lr']);
const plan = {1: lower, 2: upper, 3: cardio, 4: lower, 5: upper, 6: cardio}; // Sunday = rest
const pre = {
  1: ['Warm water with lemon', '1 banana', 'Water bottle', 'Small towel'],
  2: ['Warm water', '4 soaked almonds + 2 dates', 'Water bottle', 'Earphones'],
  3: ['Black coffee, no sugar (optional)', '1 boiled egg', 'Water bottle', 'Small towel'],
  4: ['Warm water with lemon', '1 apple', 'Water bottle', 'Earphones'],
  5: ['Warm water', '1 banana + 4 soaked almonds', 'Water bottle', 'Small towel'],
  6: ['Black coffee, no sugar (optional)', '2 dates', 'Water bottle', 'Earphones'],
  7: ['Warm water with lemon', '1 fruit of your choice'],
};

/// ---- Exercise demo poses: points H N P EL HL ER HR KL FL KR FR (x,y) ----
class D { final List<double> a, b; final int p; final List<String> t; const D(this.a, this.b, this.p, this.t); }
const muscles = {
  'jj': 'full body and cardio', 'sq': 'thighs, glutes and core', 'lg': 'thighs, glutes and balance',
  'gb': 'glutes, lower back and core', 'pu': 'chest, arms and core', 'mc': 'abs, shoulders and cardio',
  'bc': 'abs and obliques', 'pl': 'whole core and shoulders', 'lr': 'lower abs and hips', 'hk': 'cardio, legs and core',
};
const demos = {
  'jj': D([100,22,100,34,100,70,88,52,86,68,112,52,114,68,94,95,92,118,106,95,108,118], [100,22,100,34,100,70,80,28,66,12,120,28,134,12,82,94,68,116,118,94,132,116], 900,
      ['Start with feet together, arms by your sides.', 'Jump feet apart while arms swing overhead.', 'Jump back in. Keep a steady rhythm.']),
  'sq': D([100,22,100,34,98,70,102,52,108,66,102,52,108,66,98,95,96,118,100,95,102,118], [104,50,100,62,82,92,114,68,130,64,114,68,130,64,112,96,100,118,114,98,104,118], 2400,
      ['Feet shoulder-width apart, chest up.', 'Sit back like a chair, knees over toes.', 'Push through heels to stand and squeeze glutes.']),
  'lg': D([100,22,100,34,98,70,102,52,108,66,102,52,108,66,98,95,96,118,100,95,102,118], [100,38,98,50,96,84,86,62,94,72,86,62,94,72,118,90,118,118,80,106,62,116], 2400,
      ['Stand tall, hands on hips.', 'Step one foot back, lower until both knees bend about 90 degrees.', 'Push through the front heel to return. Alternate legs.']),
  'gb': D([30,108,42,110,86,114,62,114,78,116,62,114,78,116,110,88,130,116,112,90,132,116], [30,108,42,110,88,86,62,114,78,116,62,114,78,116,112,82,130,116,114,84,132,116], 2400,
      ['Lie on your back, knees bent, feet flat.', 'Push through heels and lift hips until your body is straight.', 'Squeeze glutes for 1 second, lower slowly.']),
  'pu': D([32,54,46,62,108,78,46,90,46,116,46,90,46,116,132,98,152,114,134,100,154,116], [30,86,44,94,106,102,62,106,46,116,62,106,46,116,132,108,152,114,134,110,154,116], 2400,
      ['Hands under shoulders, knees on the floor.', 'Lower your chest with the body in one line.', 'Push up without letting hips sag.']),
  'mc': D([32,52,44,58,108,74,44,88,44,116,44,88,44,116,92,92,76,104,150,96,176,116], [32,52,44,58,108,74,44,88,44,116,44,88,44,116,150,96,176,116,92,92,76,104], 800,
      ['Start in a high plank, hands under shoulders.', 'Drive one knee toward your chest, then switch fast.', 'Keep hips low and core tight.']),
  'bc': D([40,84,50,92,96,114,46,80,40,78,46,80,40,78,122,92,144,100,134,108,162,116], [40,84,50,92,96,114,46,80,40,78,46,80,40,78,134,108,162,116,122,92,144,100], 1400,
      ['Lie back, hands lightly behind your head.', 'Bring opposite elbow to knee while the other leg extends.', 'Go slow and controlled. Do not pull your neck.']),
  'pl': D([32,76,44,80,110,98,46,108,62,116,46,108,62,116,143,107,176,116,143,107,176,116], [32,74,44,78,110,95,46,108,62,116,46,108,62,116,143,105,176,116,143,105,176,116], 2600,
      ['Elbows under shoulders, body in a straight line.', 'Tighten abs and glutes, do not lift hips.', 'Breathe steadily and hold for the time.']),
  'lr': D([30,108,42,110,90,114,62,114,78,116,62,114,78,116,122,114,154,116,122,114,154,116], [30,108,42,110,90,114,62,114,78,116,62,114,78,116,92,80,94,46,96,80,98,46], 2600,
      ['Lie flat, hands under your hips, legs straight.', 'Raise legs slowly to 90 degrees.', 'Lower without touching the floor. Keep your lower back down.']),
  'hk': D([100,22,100,34,98,70,88,54,100,46,110,54,98,46,116,80,112,98,100,95,102,118], [100,22,100,34,98,70,88,54,100,46,110,54,98,46,98,95,96,118,116,80,112,98], 700,
      ['Stand tall and run on the spot.', 'Lift knees to hip height and pump your arms.', 'Land softly on the balls of your feet.']),
};

/// ---- Seasonal palette (s: 0 winter, 1 summer, 2 monsoon, 3 autumn) ----
class Pal { final Color bg, bg2, ac, gold; final int s; const Pal(this.bg, this.bg2, this.ac, this.gold, this.s); }
Pal palette() {
  final m = DateTime.now().month;
  if (m == 12 || m <= 2) return const Pal(Color(0xFF070F22), Color(0xFF12264A), Color(0xFF9FD8FF), Color(0xFFE6CF9A), 0);
  if (m <= 5) return const Pal(Color(0xFF150A05), Color(0xFF40200C), Color(0xFFFFB454), Color(0xFFFFD27A), 1);
  if (m <= 9) return const Pal(Color(0xFF031417), Color(0xFF0C3139), Color(0xFF4FD6B8), Color(0xFFBFE8D8), 2);
  return const Pal(Color(0xFF180A0C), Color(0xFF3D171B), Color(0xFFE8895A), Color(0xFFF0C08A), 3);
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    final p = palette();
    return MaterialApp(
      debugShowCheckedModeBanner: false, title: 'Rudra Fitness',
      theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: p.bg,
          colorScheme: ColorScheme.dark(primary: p.ac, secondary: p.gold),
          textTheme: GoogleFonts.plusJakartaSansTextTheme(ThemeData.dark().textTheme)),
      home: Splash(p: p),
    );
  }
}

class Part { final double x, y, r, ph; final int sp; const Part(this.x, this.y, this.r, this.sp, this.ph); }

class FX extends CustomPainter {
  final double t; final int s; final List<Part> ps; final Color c;
  FX(this.t, this.s, this.ps, this.c);
  @override
  void paint(Canvas cv, Size z) {
    final f = Paint();
    for (final q in ps) {
      final a = 2 * math.pi * (t * q.sp + q.ph);
      double x = q.x * z.width + math.sin(a) * 14;
      double y;
      if (s == 0) {
        y = ((q.y + t * q.sp) % 1) * z.height;
        f.color = Colors.white.withOpacity(.7);
        cv.drawCircle(Offset(x, y), q.r, f);
      } else if (s == 1) {
        y = (1 - ((q.y + t * q.sp) % 1)) * z.height;
        f.color = c.withOpacity(.35);
        cv.drawCircle(Offset(x, y), q.r * 1.6, f);
      } else if (s == 2) {
        y = ((q.y + t * q.sp * 6) % 1) * z.height;
        x = q.x * z.width;
        final l = Paint()..color = c.withOpacity(.35)..strokeWidth = 1;
        cv.drawLine(Offset(x, y), Offset(x + 2, y - 12), l);
      } else {
        y = ((q.y + t * q.sp) % 1) * z.height;
        f.color = c.withOpacity(.6);
        cv.save();
        cv.translate(x, y);
        cv.rotate(a);
        cv.drawOval(Rect.fromCenter(center: Offset.zero, width: q.r * 5, height: q.r * 3), f);
        cv.restore();
      }
    }
  }
  @override
  bool shouldRepaint(FX o) => true;
}

class Fig extends StatefulWidget {
  final D d; final Pal p; final String muscle;
  const Fig(this.d, this.p, this.muscle, {super.key});
  @override
  State<Fig> createState() => _FigState();
}

class _FigState extends State<Fig> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.d.p))..repeat();
  bool slow = false;
  int reps = 1;
  double _last = 0;
  @override
  void initState() {
    super.initState();
    c.addListener(() {
      if (c.value < _last && mounted) setState(() => reps++);
      _last = c.value;
    });
  }
  @override
  void dispose() { c.dispose(); super.dispose(); }
  void _speed() {
    setState(() => slow = !slow);
    c.duration = Duration(milliseconds: widget.d.p * (slow ? 2 : 1));
    c.repeat();
  }
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
            aspectRatio: 200 / 130,
            child: AnimatedBuilder(animation: c, builder: (_, __) => CustomPaint(painter: FigP((1 - math.cos(c.value * 2 * math.pi)) / 2, widget.d, widget.p)))),
        Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 6),
            child: Row(children: [
              Expanded(child: Text('Works: ${widget.muscle}', style: const TextStyle(color: Colors.white70, fontSize: 12.5))),
              Text('Rep $reps', style: TextStyle(color: widget.p.gold, fontWeight: FontWeight.w700)),
              TextButton(onPressed: _speed, child: Text(slow ? '⚡ Normal' : '🐢 Slow')),
            ])),
      ]);
}

class FigP extends CustomPainter {
  final double t; final D d; final Pal p;
  FigP(this.t, this.d, this.p);
  @override
  void paint(Canvas cv, Size s) {
    final k = s.width / 200;
    final q = [for (var i = 0; i < 11; i++) Offset((d.a[2 * i] + (d.b[2 * i] - d.a[2 * i]) * t) * k, (d.a[2 * i + 1] + (d.b[2 * i + 1] - d.a[2 * i + 1]) * t) * k)];
    Paint pen(Color c, double w) => Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = w * k..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(8 * k, 119 * k, 184 * k, 6 * k), Radius.circular(3 * k)), Paint()..color = Colors.white12);
    final core = Offset((q[1].dx + q[2].dx) / 2, (q[1].dy + q[2].dy) / 2);
    final gr = (14 + 7 * t) * k;
    cv.drawCircle(core, gr, Paint()..shader = RadialGradient(colors: [p.gold.withOpacity(.6), p.gold.withOpacity(0)]).createShader(Rect.fromCircle(center: core, radius: gr)));
    final far = Path()..moveTo(q[1].dx, q[1].dy)..lineTo(q[5].dx, q[5].dy)..lineTo(q[6].dx, q[6].dy)
      ..moveTo(q[2].dx, q[2].dy)..lineTo(q[9].dx, q[9].dy)..lineTo(q[10].dx, q[10].dy);
    final near = Path()..moveTo(q[1].dx, q[1].dy)..lineTo(q[3].dx, q[3].dy)..lineTo(q[4].dx, q[4].dy)
      ..moveTo(q[2].dx, q[2].dy)..lineTo(q[7].dx, q[7].dy)..lineTo(q[8].dx, q[8].dy);
    cv.drawPath(far, pen(Colors.white38, 8));
    cv.drawLine(q[1], q[2], pen(p.ac, 12));
    cv.drawPath(near, pen(p.ac, 8));
    for (final i in [3, 4, 7, 8, 5, 6, 9, 10]) {
      cv.drawCircle(q[i], (i.isEven ? 4.2 : 3.2) * k, Paint()..color = Colors.white);
    }
    cv.drawCircle(q[0], 9 * k, Paint()..color = Colors.white);
  }
  @override
  bool shouldRepaint(FigP o) => true;
}

List<Part> makeParts() {
  final r = math.Random(5);
  return List.generate(46, (i) => Part(r.nextDouble(), r.nextDouble(), r.nextDouble() * 2 + 1, 1 + r.nextInt(3), r.nextDouble()));
}

/// Intro screen shown when the app opens
class Splash extends StatefulWidget {
  final Pal p;
  const Splash({super.key, required this.p});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with TickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  late final AnimationController fx = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  final List<Part> parts = makeParts();
  Timer? _go;

  @override
  void initState() {
    super.initState();
    _go = Timer(const Duration(milliseconds: 3200), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (_, __, ___) => Home(p: widget.p),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child)));
    });
  }

  @override
  void dispose() { _go?.cancel(); c.dispose(); fx.dispose(); super.dispose(); }

  Animation<double> iv(double a, double b) => CurvedAnimation(parent: c, curve: Interval(a, b, curve: Curves.easeOutCubic));

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final ring = iv(0, .6), title = iv(.35, .8), tag = iv(.6, 1);
    return Scaffold(
      body: Stack(children: [
        Container(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment.topCenter, radius: 1.3, colors: [p.bg2, p.bg]))),
        Positioned.fill(child: IgnorePointer(child: AnimatedBuilder(animation: fx, builder: (_, __) => CustomPaint(painter: FX(fx.value, p.s, parts, p.ac))))),
        Center(child: AnimatedBuilder(animation: c, builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 150, height: 150, child: CustomPaint(
            painter: Ring(ring.value, p),
            child: Center(child: Opacity(opacity: ring.value, child: Transform.scale(scale: .6 + .4 * ring.value, child: Icon(Icons.fitness_center, size: 56, color: p.gold)))))),
          const SizedBox(height: 28),
          Opacity(opacity: title.value, child: Transform.translate(offset: Offset(0, 16 * (1 - title.value)), child: ShaderMask(
            shaderCallback: (r) => LinearGradient(colors: [Colors.white, p.gold]).createShader(r),
            child: Text('Rudra Fitness', style: GoogleFonts.playfairDisplay(fontSize: 40, fontWeight: FontWeight.w700, color: Colors.white))))),
          const SizedBox(height: 10),
          Opacity(opacity: tag.value, child: Text('WALK · TRAIN · TRANSFORM', style: TextStyle(color: p.gold, letterSpacing: 3, fontSize: 12, fontWeight: FontWeight.w600))),
        ]))),
      ]),
    );
  }
}

class Home extends StatefulWidget {
  final Pal p;
  const Home({super.key, required this.p});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  Timer? _t, _rt;
  int steps = 0, goal = 5000, restLeft = 0;
  bool walking = false;
  DateTime sel = DateTime.now();
  Set<String> done = {};
  double? wToday;
  List<String> wlog = [];
  final wc = TextEditingController();
  late final AnimationController _fx = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  late final List<Part> parts = () {
    final r = math.Random(5);
    return List.generate(46, (i) => Part(r.nextDouble(), r.nextDouble(), r.nextDouble() * 2 + 1, 1 + r.nextInt(3), r.nextDouble()));
  }();
  Pal get p => widget.p;

  @override
  void initState() { super.initState(); _boot(); _t = Timer.periodic(const Duration(seconds: 2), (_) => _load()); }
  @override
  void dispose() { _t?.cancel(); _rt?.cancel(); _fx.dispose(); wc.dispose(); super.dispose(); }

  Future<void> _boot() async {
    await [Permission.activityRecognition, Permission.notification].request();
    await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    initTracking();
    await _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    await sp.reload();
    final run = await FlutterForegroundTask.isRunningService;
    if (!mounted) return;
    final keys = sp.getKeys().where((k) => k.startsWith('w_')).toList()..sort();
    setState(() {
      walking = run;
      steps = sp.getString('stepDay') == dayKey(DateTime.now()) ? (sp.getInt('steps') ?? 0) : 0;
      goal = sp.getInt('goal') ?? 5000;
      done = (sp.getStringList('chk_${dayKey(sel)}') ?? []).toSet();
      wToday = sp.getDouble('w_${dayKey(sel)}');
      wlog = keys.reversed.take(5).map((k) { final z = k.substring(2).split('-'); return '${z[2]}/${z[1]}: ${sp.getDouble(k)} kg'; }).toList();
    });
  }

  Future<void> _toggle(String id) async {
    final sp = await SharedPreferences.getInstance();
    done.contains(id) ? done.remove(id) : done.add(id);
    HapticFeedback.selectionClick();
    SystemSound.play(SystemSoundType.click);
    await sp.setStringList('chk_${dayKey(sel)}', done.toList());
    setState(() {});
  }

  Future<void> _setTap(String id, int s, E e) async {
    await _toggle('$id-$s');
    final all = List.generate(e.sets, (i) => done.contains('$id-$i')).every((x) => x);
    if (done.contains('$id-$s') && !all) _rest(e.rest);
  }

  void _rest(int sec) {
    _rt?.cancel();
    setState(() => restLeft = sec);
    _rt = Timer.periodic(const Duration(seconds: 1), (t) {
      if (restLeft <= 1) {
        t.cancel();
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.click);
        if (mounted) setState(() => restLeft = 0);
      } else if (mounted) {
        setState(() => restLeft--);
      }
    });
  }

  Future<void> _saveWeight() async {
    final v = double.tryParse(wc.text.trim());
    if (v == null || v < 20 || v > 300) return;
    final sp = await SharedPreferences.getInstance();
    await sp.setDouble('w_${dayKey(sel)}', v);
    wc.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    await _load();
  }

  Future<void> _toggleWalk() async {
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    String? err;
    if (walking) {
      await stopTracking();
      if (mounted) setState(() => walking = false);
    } else {
      err = await startTracking();
      if (mounted) setState(() => walking = err == null);
    }
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err), duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Settings', onPressed: openAppSettings)));
    }
    await Future.delayed(const Duration(milliseconds: 800));
    await _load();
  }

  Future<void> _cycleGoal() async {
    const o = [5000, 7500, 10000, 12000];
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('goal', o[(o.indexOf(goal) + 1) % o.length]);
    await _load();
  }

  int _days(DateTime a, DateTime b) => (b.difference(a).inHours / 24).round();
  TextStyle serif(double s, {Color? c}) => GoogleFonts.playfairDisplay(fontSize: s, fontWeight: FontWeight.w600, color: c ?? p.gold);

  Widget card(Widget c) => Container(
        margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white12),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 30, offset: Offset(0, 12))],
          gradient: LinearGradient(colors: [Colors.white.withOpacity(.09), Colors.white.withOpacity(.03)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: c);

  static const green = Color(0xFF6EE7B7);
  static const darkGreen = Color(0xFF052A1A);

  Widget chip(String id, String label, {VoidCallback? onTap}) => FilterChip(
        label: Text(label), selected: done.contains(id), onSelected: (_) { if (onTap != null) { onTap(); } else { _toggle(id); } },
        selectedColor: green, checkmarkColor: darkGreen,
        labelStyle: TextStyle(color: done.contains(id) ? darkGreen : Colors.white, fontWeight: FontWeight.w600));

  Widget sec(String time, String title, String sub, List<Widget> kids) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 74, child: Text(time, style: serif(15))),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            if (sub.isNotEmpty) Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
            ...kids,
          ])),
        ]));

  @override
  Widget build(BuildContext context) {
    final sunday = sel.weekday == 7;
    final pr = plan[sel.weekday];
    final pl = pre[sel.weekday]!;
    final end = DateTime(planStart.year, planStart.month + planMonths, planStart.day);
    final n = _days(planStart, DateTime(sel.year, sel.month, sel.day)) + 1, tot = _days(planStart, end);
    const wd = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const mo = ['January','February','March','April','May','June','July','August','September','October','November','December'];
    final monday = sel.subtract(Duration(days: sel.weekday - 1));
    final ids = <String>{for (var i = 0; i < pl.length; i++) 'pre$i', 'cool'};
    if (!sunday) {
      ids.add('walk');
      for (final id in pr!.$2) { for (var s = 0; s < lib[id]!.sets; s++) { ids.add('$id-$s'); } }
    }
    final frac = ids.where(done.contains).length / ids.length;

    return Scaffold(
      body: Stack(children: [
        Container(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment.topCenter, radius: 1.3, colors: [p.bg2, p.bg]))),
        Positioned.fill(child: IgnorePointer(child: AnimatedBuilder(animation: _fx, builder: (_, __) => CustomPaint(painter: FX(_fx.value, p.s, parts, p.ac))))),
        SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          ShaderMask(
            shaderCallback: (r) => LinearGradient(colors: [Colors.white, p.gold]).createShader(r),
            child: Text('Rudra Fitness', style: GoogleFonts.playfairDisplay(fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white))),
          Text('${wd[sel.weekday - 1]}, ${sel.day} ${mo[sel.month - 1]} ${sel.year}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(n < 1 ? 'Your plan begins Monday, 14 December 2026' : n > tot ? 'Plan completed 🎉' : 'Day $n of $tot · Week ${(n / 7).ceil()}',
              style: TextStyle(color: p.gold, fontSize: 13)),
          const SizedBox(height: 14),
          Row(children: [for (var i = 0; i < 7; i++) Expanded(child: _dayBtn(monday.add(Duration(days: i))))]),
          const SizedBox(height: 14),
          card(Column(children: [
            SizedBox(width: 230, height: 230, child: CustomPaint(
              painter: Ring((steps / goal).clamp(0, 1).toDouble(), p),
              child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                ShaderMask(
                  shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, p.gold]).createShader(r),
                  child: Text('$steps', style: GoogleFonts.playfairDisplay(fontSize: 58, fontWeight: FontWeight.w600, color: Colors.white))),
                GestureDetector(onTap: _cycleGoal, child: Text('of $goal steps  ✎', style: const TextStyle(color: Colors.white60))),
              ])))),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _stat('${(steps * .04).round()}', 'kcal'), _stat((steps * .00075).toStringAsFixed(1), 'km'), _stat(wToday?.toString() ?? '–', 'kg')]),
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: _toggleWalk,
              style: FilledButton.styleFrom(backgroundColor: walking ? p.gold : p.ac, foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: Text(walking ? '⏹  Stop walking' : '▶  Start walking', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)))),
            const SizedBox(height: 8),
            Text(walking ? 'Counting your steps… it keeps counting with the app closed.' : 'Tap Start before you walk. Tap Stop when you finish.',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ])),
          card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sunday ? 'Sunday · Rest day' : pr!.$1, style: serif(24, c: Colors.white)),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: frac, minHeight: 6, color: p.gold, backgroundColor: Colors.white12)),
            const SizedBox(height: 6),
            sec('7:15 AM', 'Before you start', 'Take these with you',
                [Wrap(spacing: 8, children: [for (var i = 0; i < pl.length; i++) chip('pre$i', pl[i])])]),
            if (!sunday) ...[
              sec('7:45 AM', 'Walk with jog', 'Brisk walk, jog from 8:15 to 8:25 during the same walk',
                  [CheckboxListTile(contentPadding: EdgeInsets.zero, dense: true, activeColor: p.gold,
                      value: done.contains('walk'), onChanged: (_) => _toggle('walk'), title: const Text('Walk done'))]),
              sec('8:30 AM', 'Workout', 'Tap each set when done. A rest timer starts.', [for (final id in pr!.$2) _exercise(id)]),
            ],
            if (sunday) sec('Any time', 'Exercise demos', 'Tap an exercise to see how it is done',
                [Wrap(spacing: 8, children: [for (final id in lib.keys) OutlinedButton(
                    onPressed: () => _demo(id),
                    style: OutlinedButton.styleFrom(foregroundColor: p.ac, side: BorderSide(color: p.ac), visualDensity: VisualDensity.compact),
                    child: Text('▶ ${lib[id]!.n}'))])]),
            sec(sunday ? 'Any time' : '8:55 AM', sunday ? 'Recovery' : 'Cool-down stretch · 5 min',
                sunday ? 'Easy stretching, 3 litres of water, 7 to 8 hours of sleep' : '',
                [CheckboxListTile(contentPadding: EdgeInsets.zero, dense: true, activeColor: p.gold,
                    value: done.contains('cool'), onChanged: (_) => _toggle('cool'), title: Text(sunday ? 'Rest day done' : 'Stretch done'))]),
          ])),
          card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Weight', style: serif(22, c: Colors.white)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: wc, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(hintText: 'Today’s weight (kg)', filled: true, fillColor: Colors.white10,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)))),
              const SizedBox(width: 8),
              FilledButton(onPressed: _saveWeight, style: FilledButton.styleFrom(backgroundColor: p.ac, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20)), child: const Text('Save')),
            ]),
            const SizedBox(height: 8),
            Text(wlog.isEmpty ? 'No weight saved yet.' : wlog.join('  ·  '), style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
          ])),
          const SizedBox(height: 70),
        ])),
        if (restLeft > 0)
          Positioned(left: 0, right: 0, bottom: 24, child: Center(child: Container(
            padding: const EdgeInsets.fromLTRB(22, 6, 8, 6),
            decoration: BoxDecoration(color: p.gold, borderRadius: BorderRadius.circular(30)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Rest ${restLeft}s', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 16)),
              TextButton(onPressed: () { _rt?.cancel(); setState(() => restLeft = 0); }, child: const Text('Skip', style: TextStyle(color: Colors.black))),
            ])))),
      ]),
    );
  }

  Widget _exercise(String id) {
    final e = lib[id]!;
    return Padding(padding: const EdgeInsets.only(top: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(e.n, style: const TextStyle(fontWeight: FontWeight.w700))),
        OutlinedButton(onPressed: () => _demo(id), style: OutlinedButton.styleFrom(foregroundColor: p.ac, side: BorderSide(color: p.ac), visualDensity: VisualDensity.compact), child: const Text('▶ Demo')),
      ]),
      Text('${e.sets} × ${e.reps} · rest ${e.rest}s', style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [for (var s = 0; s < e.sets; s++) chip('$id-$s', 'Set ${s + 1}', onTap: () => _setTap(id, s, e))]),
    ]));
  }

  void _demo(String id) {
    final d = demos[id];
    if (d == null) return;
    final e = lib[id]!;
    showModalBottomSheet(
      context: context, backgroundColor: p.bg2, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(e.n, style: serif(26, c: Colors.white)),
        Text('${e.sets} × ${e.reps} · rest ${e.rest}s', style: const TextStyle(color: Colors.white60)),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(18), child: Container(color: Colors.white10, child: Fig(d, p, muscles[id] ?? ''))),
        const SizedBox(height: 12),
        for (var i = 0; i < d.t.length; i++) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${i + 1}. ${d.t[i]}')),
        const SizedBox(height: 8),
      ])));
  }

  Widget _stat(String v, String l) => Column(children: [Text(v, style: serif(24)), Text(l, style: const TextStyle(color: Colors.white54, fontSize: 12))]);

  Widget _dayBtn(DateTime d) {
    final on = dayKey(d) == dayKey(sel);
    const l = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return GestureDetector(
      onTap: () { sel = d; _load(); },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3), padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
            color: on ? p.ac : Colors.white.withOpacity(.06), border: Border.all(color: Colors.white12)),
        child: Column(children: [
          Text(l[d.weekday - 1], style: TextStyle(fontSize: 11, color: on ? Colors.black87 : Colors.white60)),
          Text('${d.day}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: on ? Colors.black : Colors.white)),
          Text(d.weekday == 7 ? 'Rest' : '', style: TextStyle(fontSize: 10, color: on ? Colors.black87 : p.gold)),
        ])));
  }
}

class Ring extends CustomPainter {
  final double v; final Pal p;
  Ring(this.v, this.p);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromCircle(center: s.center(Offset.zero), radius: s.width / 2 - 10);
    c.drawCircle(s.center(Offset.zero), s.width / 2 - 24, Paint()..color = p.ac.withOpacity(.12)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
    final base = Paint()..style = PaintingStyle.stroke..strokeWidth = 12..color = Colors.white12;
    final arc = Paint()..style = PaintingStyle.stroke..strokeWidth = 12..strokeCap = StrokeCap.round
      ..shader = SweepGradient(startAngle: 0, endAngle: 2 * math.pi, transform: const GradientRotation(-math.pi / 2), colors: [p.ac, p.gold]).createShader(r);
    c.drawArc(r, 0, 2 * math.pi, false, base);
    if (v > 0) c.drawArc(r, -math.pi / 2, 2 * math.pi * v, false, arc);
  }
  @override
  bool shouldRepaint(Ring o) => o.v != v;
}
