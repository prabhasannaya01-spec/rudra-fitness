import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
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

/// ---- Seasonal palette ----
class Pal { final Color bg, bg2, ac, gold; const Pal(this.bg, this.bg2, this.ac, this.gold); }
Pal palette() {
  final m = DateTime.now().month;
  if (m == 12 || m <= 2) return const Pal(Color(0xFF070F22), Color(0xFF12264A), Color(0xFF9FD8FF), Color(0xFFE6CF9A));
  if (m <= 5) return const Pal(Color(0xFF150A05), Color(0xFF40200C), Color(0xFFFFB454), Color(0xFFFFD27A));
  if (m <= 9) return const Pal(Color(0xFF031417), Color(0xFF0C3139), Color(0xFF4FD6B8), Color(0xFFBFE8D8));
  return const Pal(Color(0xFF180A0C), Color(0xFF3D171B), Color(0xFFE8895A), Color(0xFFF0C08A));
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
      home: Home(p: p),
    );
  }
}

class Home extends StatefulWidget {
  final Pal p;
  const Home({super.key, required this.p});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Timer? _t;
  int steps = 0, goal = 5000;
  DateTime sel = DateTime.now();
  Set<String> done = {};
  Pal get p => widget.p;

  @override
  void initState() { super.initState(); _boot(); _t = Timer.periodic(const Duration(seconds: 2), (_) => _load()); }
  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  Future<void> _boot() async {
    await [Permission.activityRecognition, Permission.notification].request();
    await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    initTracking();
    await startTracking();
    await _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    await sp.reload();
    if (!mounted) return;
    setState(() {
      steps = sp.getString('stepDay') == dayKey(DateTime.now()) ? (sp.getInt('steps') ?? 0) : 0;
      goal = sp.getInt('goal') ?? 5000;
      done = (sp.getStringList('chk_${dayKey(sel)}') ?? []).toSet();
    });
  }

  Future<void> _toggle(String id) async {
    final sp = await SharedPreferences.getInstance();
    done.contains(id) ? done.remove(id) : done.add(id);
    await sp.setStringList('chk_${dayKey(sel)}', done.toList());
    setState(() {});
  }

  int _days(DateTime a, DateTime b) => (b.difference(a).inHours / 24).round();

  TextStyle serif(double s, {Color? c}) => GoogleFonts.playfairDisplay(fontSize: s, fontWeight: FontWeight.w600, color: c ?? p.gold);

  Widget card(Widget c) => Container(
        margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white12),
          gradient: LinearGradient(colors: [Colors.white.withOpacity(.08), Colors.white.withOpacity(.025)],
              begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: c);

  Widget chip(String id, String label) => FilterChip(
        label: Text(label), selected: done.contains(id), onSelected: (_) => _toggle(id),
        selectedColor: const Color(0xFF6EE7B7), checkmarkColor: const Color(0xFF052A1A),
        labelStyle: TextStyle(color: done.contains(id) ? const Color(0xFF052A1A) : Colors.white, fontWeight: FontWeight.w600));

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
    final end = DateTime(planStart.year, planStart.month + planMonths, planStart.day);
    final n = _days(planStart, DateTime(sel.year, sel.month, sel.day)) + 1, tot = _days(planStart, end);
    const wd = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const mo = ['January','February','March','April','May','June','July','August','September','October','November','December'];
    final monday = sel.subtract(Duration(days: sel.weekday - 1));
    final k = dayKey(sel);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: RadialGradient(center: Alignment.topCenter, radius: 1.3, colors: [p.bg2, p.bg])),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          ShaderMask(
            shaderCallback: (r) => LinearGradient(colors: [Colors.white, p.gold]).createShader(r),
            child: Text('Rudra Fitness', style: GoogleFonts.playfairDisplay(fontSize: 34, fontWeight: FontWeight.w700, color: Colors.white))),
          Text('${wd[sel.weekday - 1]}, ${sel.day} ${mo[sel.month - 1]} ${sel.year}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(n < 1 ? 'Your plan begins Monday, 14 December 2026' : n > tot ? 'Plan completed 🎉' : 'Day $n of $tot · Week ${(n / 7).ceil()}',
              style: TextStyle(color: p.gold, fontSize: 13)),
          const SizedBox(height: 14),
          Row(children: [for (var i = 0; i < 7; i++) Expanded(child: _dayBtn(monday.add(Duration(days: i))))]),
          const SizedBox(height: 14),
          card(Column(children: [
            SizedBox(width: 220, height: 220, child: CustomPaint(
              painter: Ring((steps / goal).clamp(0, 1).toDouble(), p),
              child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$steps', style: serif(56, c: Colors.white)),
                Text('of $goal steps', style: const TextStyle(color: Colors.white60)),
              ])))),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _stat('${(steps * .04).round()}', 'kcal'), _stat((steps * .00075).toStringAsFixed(1), 'km')]),
            const SizedBox(height: 8),
            const Text('Counting runs in the background with a notification, even when the app is closed.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
          ])),
          card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sunday ? 'Sunday · Rest day' : pr!.$1, style: serif(24, c: Colors.white)),
            const SizedBox(height: 6),
            sec('7:15 AM', 'Before you start', 'Take these with you',
                [Wrap(spacing: 8, children: [for (var i = 0; i < pre[sel.weekday]!.length; i++) chip('pre$i', pre[sel.weekday]![i])])]),
            if (!sunday) ...[
              sec('7:45 AM', 'Walk with jog', 'Brisk walk, jog from 8:15 to 8:25 during the same walk',
                  [CheckboxListTile(contentPadding: EdgeInsets.zero, dense: true, activeColor: p.gold,
                      value: done.contains('walk'), onChanged: (_) => _toggle('walk'), title: const Text('Walk done'))]),
              sec('8:30 AM', 'Workout', 'Tap each set when done', [
                for (final id in pr!.$2) _exercise(id),
              ]),
            ],
            sec(sunday ? 'Any time' : '8:55 AM', sunday ? 'Recovery' : 'Cool-down stretch · 5 min',
                sunday ? 'Easy stretching, 3 litres of water, 7 to 8 hours of sleep' : '',
                [CheckboxListTile(contentPadding: EdgeInsets.zero, dense: true, activeColor: p.gold,
                    value: done.contains('cool'), onChanged: (_) => _toggle('cool'), title: Text(sunday ? 'Rest day done' : 'Stretch done'))]),
          ])),
        ])),
      ),
    );
  }

  Widget _exercise(String id) {
    final e = lib[id]!;
    return Padding(padding: const EdgeInsets.only(top: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(e.n, style: const TextStyle(fontWeight: FontWeight.w700)),
      Text('${e.sets} × ${e.reps} · rest ${e.rest}s', style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [for (var s = 0; s < e.sets; s++) chip('$id-$s', 'Set ${s + 1}')]),
    ]));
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
    final r = Rect.fromCircle(center: s.center(Offset.zero), radius: s.width / 2 - 8);
    final base = Paint()..style = PaintingStyle.stroke..strokeWidth = 12..color = Colors.white12;
    final arc = Paint()..style = PaintingStyle.stroke..strokeWidth = 12..strokeCap = StrokeCap.round
      ..shader = SweepGradient(startAngle: -math.pi / 2, endAngle: 1.5 * math.pi, colors: [p.ac, p.gold]).createShader(r);
    c.drawArc(r, 0, 2 * math.pi, false, base);
    c.drawArc(r, -math.pi / 2, 2 * math.pi * v, false, arc);
  }
  @override
  bool shouldRepaint(Ring o) => o.v != v;
}
