import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'splash/splash_screen.dart';
import 'v2/ui.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await NotificationService.instance.initialize().catchError((_) {});

  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'AIY Food',
      'MiniLM',
    ], await rootBundle.loadString('assets/LICENSE-aiy.txt'));
    yield LicenseEntryWithLineBreaks([
      'Manrope',
    ], await rootBundle.loadString('assets/OFL.txt'));
  });
  runApp(const FitFlowApp());
}

class FitFlowApp extends StatelessWidget {
  const FitFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FitFlow',
      theme: fitTheme(),
      home: const SplashScreen(),
    );
  }
}
