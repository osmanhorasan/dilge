import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers.dart';
import 'theme.dart';
import 'screens/home.dart';
import 'screens/dictionary.dart';
import 'screens/map_screen.dart';
import 'screens/review.dart';
import 'screens/profile.dart';
import 'screens/onboarding.dart';

void main() {
  runApp(const ProviderScope(child: BilgeApp()));
}

class BilgeApp extends ConsumerWidget {
  const BilgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    return MaterialApp(
      title: 'Bilge',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeFor(p.themeId, p.lightMode),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx)
            .copyWith(textScaler: TextScaler.linear(p.fontScale)),
        child: child!,
      ),
      home: const Bootstrap(),
    );
  }
}

/// Waits for dataset + progress to load before showing the shell.
class Bootstrap extends ConsumerWidget {
  const Bootstrap({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ds = ref.watch(datasetReadyProvider);
    final pr = ref.watch(progressReadyProvider);

    if (ds.isLoading || pr.isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.green.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.public,
                    size: 56, color: AppTheme.green),
              ).animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleXY(begin: 1.0, end: 1.08, duration: 900.ms),
              const SizedBox(height: 16),
              Text('Bilge',
                  style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1)),
              const SizedBox(height: 4),
              Text('İngilizce kelime yolculuğu',
                  style: TextStyle(color: AppTheme.textMuted)),
              const SizedBox(height: 28),
              const SizedBox(
                  width: 140,
                  child: LinearProgressIndicator(
                      minHeight: 4,
                      borderRadius:
                          BorderRadius.all(Radius.circular(2)))),
            ],
          ),
        ),
      );
    }
    if (ds.hasError) {
      return Scaffold(body: Center(child: Text('Hata: ${ds.error}')));
    }
    ref.read(ttsProvider).init();
    _syncBackground(ref);
    final p = ref.read(progressProvider);
    ref.read(ttsProvider)
      ..onlineVoice = p.onlineVoice
      ..setVoice(gender: p.voiceGender, age: p.voiceAge);
    if (!p.onboarded) {
      return const OnboardingScreen();
    }
    return const AppShell();
  }
}

Future<void> _syncBackground(WidgetRef ref) async {
  final n = ref.read(notificationProvider);
  final ds = ref.read(datasetReadyProvider).value!;
  final p = ref.read(progressProvider);
  await n.init();
  await n.syncReminder(p);
  await n.syncWordDrops(ds, p);
  await n.syncWidget(ds, p);
  await n.syncOverlay(ds, p);
  // ambient focus music (loops app-wide if enabled)
  if (p.ambience.isNotEmpty) {
    ref.read(sfxProvider).setAmbience(p.ambience);
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Turkish spoken greeting with today's data — once per launch.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = ref.read(progressProvider);
      if (!p.sfxOn) return;
      await Future.delayed(const Duration(milliseconds: 900));
      final tts = ref.read(ttsProvider);
      final due = p.dueCount;
      final parts = [
        'Bilge\'ye hoş geldin!',
        if (p.streak > 1) 'Serin ${p.streak} günde.',
        if (due > 0)
          'Bugün $due kelime tekrar bekliyor.'
        else
          'Bugünkü hedefin ${p.dailyGoal} puan.',
      ];
      await tts.speakTr(parts.join(' '));
    });
  }

  @override
  Widget build(BuildContext context) {
    final due = ref.watch(progressProvider).dueCount;
    final screens = [
      const HomeScreen(),
      ReviewScreen(onStarted: () => setState(() => _tab = 0)),
      const MapScreen(),
      const DictionaryScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: screens[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.map), label: 'Yol'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: due > 0,
              label: Text('$due'),
              child: Icon(Icons.replay),
            ),
            label: 'Pratik',
          ),
          const NavigationDestination(
              icon: Icon(Icons.hub), label: 'Harita'),
          const NavigationDestination(
              icon: Icon(Icons.menu_book), label: 'Sözlük'),
          const NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
