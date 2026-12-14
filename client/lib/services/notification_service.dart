import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_service.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'fitflow_notifications',
    'FitFlow Notifications',
    description: 'FitFlow Notifications',
    importance: Importance.high,
  );

  Future<void> initialize() async {
    await _requestPermission();
    await _initializeLocalNotifications();
    await _initializeFirebaseMessaging();
  }

  static const _waterId = 77811;

  Future<void> restoreWaterReminder(int? hours) async {
    final pending = await _localNotifications.pendingNotificationRequests();
    final active = pending.where((r) => r.id == _waterId).firstOrNull;
    // Keep the existing countdown. Legacy daily reminders have no payload.
    if (hours == null ? active == null : active?.payload == 'water:$hours') {
      return;
    }
    await waterReminder(hours);
  }

  Future<void> waterReminder(int? hours) async {
    if (hours == null) {
      await _localNotifications.cancel(_waterId);
      return;
    }
    RangeError.checkValueInInterval(hours, 1, 24);
    final settings = await _messaging.requestPermission(
      alert: true,
      sound: true,
    );
    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      throw StateError('Permission denied');
    }
    await _localNotifications.periodicallyShowWithDuration(
      _waterId,
      'Water break',
      'Time for a drink? Log your water in FitFlow.',
      Duration(hours: hours),
      const NotificationDetails(
        android: AndroidNotificationDetails('hydration', 'Water reminders'),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'water:$hours',
    );
  }

  Future<void> _requestPermission() async {
    if (Platform.isAndroid || Platform.isIOS) {
      await _messaging.requestPermission(alert: true, badge: true, sound: true);
    }
  }

  Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const iosSettings = DarwinInitializationSettings();

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) {
        debugPrint("Notification tapped");
      },
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
  }

  Future<void> _initializeFirebaseMessaging() async {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      showNotification(
        title: message.notification?.title ?? "FitFlow",
        body: message.notification?.body ?? "",
      );
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint("Notification clicked");
    });
  }

  Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'fitflow_notifications',
          'FitFlow Notifications',
          channelDescription: 'FitFlow Notifications',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> showWelcomeNotification() async {
    await showNotification(
      title: "Welcome to FitFlow",
      body: "Your fitness journey starts today!",
    );

    await ApiService.addNotification(
      title: "Welcome",
      message: "Your fitness journey starts today!",
      type: "welcome",
    );
  }

  Future<void> showLoginSuccess() async {
    await showNotification(
      title: "Welcome Back",
      body: "Let's achieve today's fitness goals!",
    );

    await ApiService.addNotification(
      title: "Welcome Back",
      message: "Let's achieve today's fitness goals!",
      type: "login",
    );
  }

  Future<void> showWorkoutSaved() async {
    await showNotification(
      title: "Workout Saved",
      body: "Awesome! Keep your streak alive.",
    );

    await ApiService.addNotification(
      title: "Workout Saved",
      message: "Awesome! Keep your streak alive.",
      type: "workout",
    );
  }

  Future<void> showWorkoutUpdated() async {
    await showNotification(
      title: "Workout Updated",
      body: "Your workout has been updated successfully.",
    );

    await ApiService.addNotification(
      title: "Workout Updated",
      message: "Your workout has been updated successfully.",
      type: "workout",
    );
  }

  Future<void> showWorkoutDeleted() async {
    await showNotification(
      title: "Workout Deleted",
      body: "The workout has been removed.",
    );

    await ApiService.addNotification(
      title: "Workout Deleted",
      message: "The workout has been removed.",
      type: "workout",
    );
  }

  Future<void> showWaterLogged() async {
    await showNotification(
      title: "Water Logged",
      body: "Great! Keep yourself hydrated.",
    );

    await ApiService.addNotification(
      title: "Water Logged",
      message: "Great! Keep yourself hydrated.",
      type: "water",
    );
  }

  Future<void> showCaloriesUpdated() async {
    await showNotification(
      title: "Calories Updated",
      body: "Your calorie intake has been saved.",
    );

    await ApiService.addNotification(
      title: "Calories Updated",
      message: "Your calorie intake has been saved.",
      type: "calorie",
    );
  }

  Future<void> showWeightUpdated() async {
    await showNotification(
      title: "Weight Updated",
      body: "Your latest weight has been recorded.",
    );

    await ApiService.addNotification(
      title: "Weight Updated",
      message: "Your latest weight has been recorded.",
      type: "weight",
    );
  }

  Future<void> showBMIUpdated() async {
    await showNotification(
      title: "BMI Updated",
      body: "Your BMI has been calculated successfully.",
    );

    await ApiService.addNotification(
      title: "BMI Updated",
      message: "Your BMI has been calculated successfully.",
      type: "bmi",
    );
  }

  Future<void> showProfileUpdated() async {
    await showNotification(
      title: "Profile Updated",
      body: "Your personal information has been updated successfully.",
    );

    await ApiService.addNotification(
      title: "Profile Updated",
      message: "Your personal information has been updated successfully.",
      type: "profile",
    );
  }
}
