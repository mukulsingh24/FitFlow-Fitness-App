import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../auth/login.dart';
import '../services/notification_service.dart';
import 'personal_information.dart';
import '../services/api_service.dart';
import 'package:url_launcher/url_launcher.dart';

import '../v2/journal.dart';
import '../v2/ui.dart';
import '../v2/meals.dart';
import '../v2/hydration.dart';
import '../v2/photos.dart';
import '../v2/report.dart';
import 'health.dart';

class ProfileScreen extends StatefulWidget {
  final Journal j;
  const ProfileScreen(this.j, {super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<RowData> profile = ApiService.getProfile();

  Future<void> _openWebsite() async {
    final Uri url = Uri.parse('https://fitflow9.vercel.app/');

    await _launch(url, mode: LaunchMode.externalApplication);
  }

  Future<void> _launch(
    Uri uri, {
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    try {
      if (await launchUrl(uri, mode: mode)) return;
    } catch (_) {}
    if (mounted) toast(context, 'Could not open $uri');
  }

  Future<void> logout(BuildContext context) async {
    await NotificationService.instance.waterReminder(null).catchError((_) {});
    await FirebaseAuth.instance.signOut();

    if (!context.mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> licenses() async {
    final notice = await rootBundle.loadString('assets/NOTICE.txt');
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Sources & licenses')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(notice),
                  TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: "FitFlow",
                      applicationVersion: "2.1.0",
                    ),
                    child: const Text('Software licenses'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> reload() async {
    setState(() => profile = ApiService.getProfile());
    await widget.j.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.j;
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: j,
          builder: (context, _) => FutureBuilder<RowData>(
            future: profile,
            builder: (context, snapshot) {
              final data = snapshot.data;
              final name = data?['name'] ?? j.name;
              final dob = DateTime.tryParse(data?['date_of_birth'] ?? '');
              final today = j.now;
              final age = dob == null
                  ? null
                  : today.year -
                        dob.year -
                        (today.isBefore(
                              DateTime(today.year, dob.month, dob.day),
                            )
                            ? 1
                            : 0);
              final details = [
                if (age != null) '$age years',
                if (data?['gender'] != null) data!['gender'],
              ].join(' · ');
              final goal = j.goals;
              return page([
                panel([
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 31,
                        backgroundColor: lime,
                        foregroundImage: user?.photoURL == null
                            ? null
                            : NetworkImage(user!.photoURL!),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          size: 32,
                          color: ink,
                        ),
                      ),
                      gap(),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name.isEmpty ? 'FitFlow member' : name,
                              style: type(22, Colors.white),
                            ),
                            if (details.isNotEmpty) note(details, color: lime),
                          ],
                        ),
                      ),
                    ],
                  ),
                  gap(),
                  note(
                    data?['email'] ?? user?.email ?? '',
                    color: Colors.white,
                  ),
                  const Divider(color: Colors.white24, height: 32),
                  label('Fitness focus', lime),
                  gap(6),
                  Text(
                    "${goal['focus']} · ${goal['sessions']} days a week",
                    style: type(18, Colors.white),
                  ),
                  gap(6),
                  note(
                    "${goal['kcal']} kcal · ${goal['protein']} g protein per day",
                    color: Colors.white,
                  ),
                ], color: ink),
                if (snapshot.hasError)
                  TextButton(
                    onPressed: reload,
                    child: const Text('Could not load personal details. Retry'),
                  ),
                gap(),
                panel([
                  rowLink(
                    Icons.person_outline,
                    'Personal information',
                    'Name, date of birth and gender',
                    () async {
                      if (await open<bool>(
                                context,
                                const PersonalInformationScreen(),
                              ) ==
                              true &&
                          mounted) {
                        await reload();
                      }
                    },
                  ),
                  rowLink(
                    Icons.tune,
                    'Goals & preferences',
                    'Training, diet and nutrition',
                    () => goalsSheet(context, j),
                    color: lime,
                  ),
                  rowLink(
                    Icons.monitor_heart_outlined,
                    'Health',
                    [
                      if (j.weights.isNotEmpty)
                        "${fmt(j.weights.first['weight'])} kg",
                      if (j.bmi.isNotEmpty) "BMI ${fmt(j.bmi.first['bmi'])}",
                      "${j.ml} ml today",
                    ].join(' · '),
                    () async {
                      await open(context, HealthScreen(j));
                      await j.refresh();
                    },
                    color: peach,
                  ),
                  rowLink(
                    Icons.water_drop_outlined,
                    'Water reminders',
                    j.reminderInterval == null
                        ? 'Off'
                        : 'Every ${j.reminderInterval} h',
                    () => WaterReminders(j).edit(context),
                    color: sky,
                  ),
                ], padding: 10),
                gap(),
                panel([
                  ReportLink(j, today),
                  rowLink(
                    Icons.add_a_photo_outlined,
                    'Progress photos',
                    'Monthly comparison',
                    () => open(context, ProgressPhotos(j.uid, today)),
                    color: lilac,
                  ),
                ], padding: 10),
                gap(),
                label('FitFlow'),
                gap(8),
                panel([
                  rowLink(
                    Icons.info_outline,
                    'Sources & licenses',
                    'FitFlow 2.1',
                    licenses,
                  ),
                  rowLink(Icons.language, 'Visit FitFlow', '', _openWebsite),
                  rowLink(
                    Icons.mail_outline,
                    'Contact us',
                    'rmks1004@gmail.com',
                    () => _launch(
                      Uri(
                        scheme: 'mailto',
                        path: 'rmks1004@gmail.com',
                        queryParameters: {'subject': 'FitFlow Support'},
                      ),
                    ),
                  ),
                ], padding: 10),
                gap(),
                OutlinedButton.icon(
                  onPressed: () => logout(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('Log out'),
                ),
              ], refresh: reload);
            },
          ),
        ),
      ),
    );
  }
}
