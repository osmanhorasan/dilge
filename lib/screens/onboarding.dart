import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers.dart';
import '../sfx.dart';
import '../theme.dart';
import '../widgets.dart';
import '../main.dart';

/// First-launch wizard: goal, accent, ambience, notifications.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen> {
  int _page = 0;
  int _goal = 50;
  String _age = 'adult'; // 'child' | 'teen' | 'adult' | 'senior'
  bool _british = false;
  String _ambience = '';
  bool _notif = true;

  void _finish() async {
    final p = ref.read(progressProvider);
    p.setDailyGoal(_goal);
    p.setAgeGroup(_age);
    // younger learners get larger text by default
    if ((_age == 'child' || _age == 'teen') && p.fontScale < 1.15) {
      p.setFontScale(1.15);
    }
    p.setAmbience(_ambience);
    p.setNotif(_notif);
    p.setOnboarded();
    ref.read(britishAccentProvider.notifier).state = _british;
    ref.read(ttsProvider).setAccent(_british);
    if (_ambience.isNotEmpty) {
      ref.read(sfxProvider).setAmbience(_ambience);
    }
    if (_notif) {
      final n = ref.read(notificationProvider);
      await n.init();
      await n.syncReminder(p);
    }
    ref.read(sfxProvider).play(Sfx.splashBurst);
    if (mounted) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AppShell()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: switch (_page) {
            0 => _welcome(),
            1 => _pickGoal(),
            2 => _pickAge(),
            3 => _pickAccent(),
            4 => _pickAmbience(),
            _ => _pickNotif(),
          },
        ),
      ),
    );
  }

  Widget _welcome() => Column(children: [
        const Spacer(),
        ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Image.asset('assets/brand/hero.webp',
              height: 220,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.public, size: 140)),
        ).animate().fadeIn().scaleXY(begin: 0.9, end: 1),
        const SizedBox(height: 24),
        Text('Dilge\'ye hoş geldin',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Text(
            '7.298 kelime, gerçek telaffuz ve oyunlaştırılmış\nbir yolculuk seni bekliyor.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, height: 1.4)),
        const Spacer(),
        DuoButton(
            onPressed: () {
              ref.read(sfxProvider).play(Sfx.tap);
              setState(() => _page = 1);
            },
            child: _btnText('BAŞLAYALIM')),
      ]);

  Widget _pickGoal() => _step(
        title: 'Günlük hedefin ne olsun?',
        child: Column(children: [
          for (final (label, xp) in [
            ('Rahat — 30 puan', 30),
            ('Normal — 50 puan', 50),
            ('Ciddi — 100 puan', 100),
            ('Yoğun — 200 puan', 200),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _choice(
                label,
                _goal == xp,
                () => setState(() => _goal = xp),
              ),
            ),
        ]),
        onNext: () => setState(() => _page = 2),
      );

  Widget _pickAge() => _step(
        title: 'Kaç yaşındasın?',
        child: Column(children: [
          _choice('Çocuk (12 ve altı)', _age == 'child',
              () => setState(() => _age = 'child')),
          const SizedBox(height: 10),
          _choice('Genç (13-17)', _age == 'teen',
              () => setState(() => _age = 'teen')),
          const SizedBox(height: 10),
          _choice('Yetişkin (18-64)', _age == 'adult',
              () => setState(() => _age = 'adult')),
          const SizedBox(height: 10),
          _choice('Yaşlı (65+)', _age == 'senior',
              () => setState(() => _age = 'senior')),
        ]),
        onNext: () => setState(() => _page = 3),
      );

  Widget _pickAccent() => _step(
        title: 'Hangi aksanı tercih edersin?',
        child: Column(children: [
          _choice('Amerikan İngilizcesi (US)', !_british,
              () => setState(() => _british = false)),
          const SizedBox(height: 10),
          _choice('İngiliz İngilizcesi (UK)', _british,
              () => setState(() => _british = true)),
        ]),
        onNext: () => setState(() => _page = 4),
      );

  Widget _pickAmbience() => _step(
        title: 'Çalışırken ortam sesi ister misin?',
        child: Column(children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              label: Text('Kapalı'),
              selected: _ambience.isEmpty,
              onSelected: (_) =>
                  setState(() => _ambience = ''),
            ),
            for (final e in Sfx.ambienceNames.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: _ambience == e.key,
                onSelected: (_) {
                  setState(() => _ambience = e.key);
                  ref.read(sfxProvider).setAmbience(e.key);
                },
              ),
          ]),
        ]),
        onNext: () {
          setState(() => _page = 5);
        },
      );

  Widget _pickNotif() => _step(
        title: 'Hatırlatmalar açılsın mı?',
        child: Column(children: [
          _choice('Günlük hatırlatma (20:00)', _notif,
              () => setState(() => _notif = !_notif)),
          const SizedBox(height: 10),
          Text('Serini korumana yardımcı olur.\nProfil\'den her zaman değiştirebilirsin.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
        ]),
        onNext: _finish,
        nextLabel: 'YOLCULUĞA BAŞLA',
      );

  Widget _choice(String label, bool selected, VoidCallback onTap) =>
      InkWell(
        onTap: () {
          ref.read(sfxProvider).play(Sfx.tap);
          onTap();
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primary.withValues(alpha: 0.15)
                : AppTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: selected ? AppTheme.primary : AppTheme.border,
                width: 2),
          ),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15))),
            if (selected)
              Icon(Icons.check_circle, color: AppTheme.primary),
          ]),
        ),
      );

  Widget _step(
          {required String title,
          required Widget child,
          required VoidCallback onNext,
          String nextLabel = 'DEVAM'}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 30),
        Text(title,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 28),
        child,
        const Spacer(),
        DuoButton(onPressed: onNext, child: _btnText(nextLabel)),
      ]);

  Widget _btnText(String t) => Text(t,
      style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
          color: Colors.white));
}
