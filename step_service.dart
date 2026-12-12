import 'dart:async';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:pedometer/pedometer.dart';
import 'package:shared_preferences/shared_preferences.dart';

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

@pragma('vm:entry-point')
void startCallback() => FlutterForegroundTask.setTaskHandler(StepHandler());

/// Runs in the background service, even when the app is closed.
class StepHandler extends TaskHandler {
  StreamSubscription<StepCount>? _sub;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _sub = Pedometer.stepCountStream.listen(_onStep, onError: (_) {});
  }

  Future<void> _onStep(StepCount e) async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    final today = dayKey(DateTime.now());
    final raw = e.steps;
    int steps = p.getInt('steps') ?? 0;
    final last = p.getInt('last') ?? raw;
    if (p.getString('stepDay') != today) {
      steps = 0; // new day
    } else {
      var delta = raw - last;
      if (delta < 0) delta = raw; // phone restarted
      steps += delta;
    }
    await p.setInt('steps', steps);
    await p.setInt('last', raw);
    await p.setString('stepDay', today);
    final goal = p.getInt('goal') ?? 5000;
    FlutterForegroundTask.updateService(
      notificationTitle: 'Rudra Fitness',
      notificationText: '$steps / $goal steps today',
    );
  }

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _sub?.cancel();
  }
}

void initTracking() {
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'rudra_steps',
      channelName: 'Step counter',
      channelImportance: NotificationChannelImportance.LOW,
      priority: NotificationPriority.LOW,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.nothing(),
      autoRunOnBoot: true,
      allowWakeLock: true,
    ),
  );
}

Future<void> startTracking() async {
  if (await FlutterForegroundTask.isRunningService) return;
  await FlutterForegroundTask.startService(
    serviceId: 256,
    notificationTitle: 'Rudra Fitness',
    notificationText: 'Counting your steps…',
    callback: startCallback,
  );
}
