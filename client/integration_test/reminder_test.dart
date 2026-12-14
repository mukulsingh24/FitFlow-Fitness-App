import 'package:client/firebase_options.dart';
import 'package:client/services/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

// Run on a test device with app notifications allowed.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Replace and cancel a repeating water notification', (
    tester,
  ) async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final service = NotificationService.instance;
    await service.initialize();
    final notifications = FlutterLocalNotificationsPlugin();
    Future<List<String?>> water() async => [
      for (final request in await notifications.pendingNotificationRequests())
        if (request.id == 77811) request.payload,
    ];
    addTearDown(() => service.waterReminder(null));
    await service.waterReminder(2);
    expect(await water(), ['water:2']);
    await service.restoreWaterReminder(2);
    await service.waterReminder(4);
    expect(await water(), ['water:4']);
    await service.waterReminder(null);
    expect(await water(), isEmpty);
  });
}
