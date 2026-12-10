import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'state/progress.dart';
import 'ui/common.dart';
import 'ui/other_screens.dart';
import 'ui/path_screen.dart';
import 'ui/reminders.dart';
import 'ui/talk_screen.dart';
import 'ui/updater.dart';

final rootMessenger = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await progress.load();
  // XP kazanıldığında hatırlatmaları güncelle (bugün çalıştıysan bugünkü bildirim iptal olur).
  progress.onActivity = () => unawaited(Reminders.reschedule());
  runApp(const LisanApp());
  unawaited(Reminders.reschedule());
}

class LisanApp extends StatelessWidget {
  const LisanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lisan',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scaffoldMessengerKey: rootMessenger,
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    progress.addListener(_announceBadges);
    // Açılışta (günde bir kez) GitHub'da yeni sürüm var mı bak.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(Updater.checkOnStartup(context));
    });
  }

  @override
  void dispose() {
    progress.removeListener(_announceBadges);
    super.dispose();
  }

  /// Yeni kazanılan rozetleri hangi ekranda olunursa olsun duyurur.
  void _announceBadges() {
    if (progress.pendingBadges.isEmpty) return;
    final list = List.of(progress.pendingBadges);
    progress.pendingBadges.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final b in list) {
        rootMessenger.currentState?.showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
          duration: const Duration(seconds: 3),
          content: Row(children: [
            Text(b.emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Yeni rozet: ${b.title}\n${b.description}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ]),
        ));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const pages = [PathScreen(), TalkScreen(), PracticeScreen(), WordsScreen(), ProfileScreen()];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.primary.withValues(alpha: .12),
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Öğren'),
          NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded), label: 'Konuş'),
          NavigationDestination(
              icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Pratik'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Kelimeler'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
