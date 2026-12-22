import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers.dart';
import '../theme.dart';
import 'lesson.dart';
import 'reading.dart';
import 'shadowing.dart';
import 'time_attack.dart';
import 'word_speaking.dart';

/// Practice hub: review, training, mistakes, listening, daily
/// challenge, time attack — all non-map game modes.
class ReviewScreen extends ConsumerWidget {
  final VoidCallback? onStarted;
  const ReviewScreen({super.key, this.onStarted});

  Future<void> _start(BuildContext context, WidgetRef ref,
      {bool practice = false,
      bool mistakes = false,
      bool listening = false,
      bool boss = false,
      bool challenge = false,
      bool mixed = false}) async {
    final ds = ref.read(datasetReadyProvider).value!;
    final progress = ref.read(progressProvider);

    List<String> ids;
    String title;
    if (mistakes) {
      ids = progress.mistakeIds().take(12).toList();
      title = 'Hata Günlüğü';
    } else if (practice || listening || boss || challenge) {
      final seen = progress.srs.entries
          .where((e) => e.value.seen)
          .toList()
        ..sort((a, b) => a.value.stage.compareTo(b.value.stage));
      ids = seen.map((e) => e.key).toList();
      if (challenge) {
        // deterministic daily pick: rotate the list by day-of-year
        final day = DateTime.now()
            .difference(DateTime(DateTime.now().year))
            .inDays;
        final rot = ids.isEmpty ? 0 : day % ids.length;
        ids = [...ids.sublist(rot), ...ids.sublist(0, rot)]
            .take(15)
            .toList();
      } else {
        ids = ids.take(boss ? 24 : 12).toList();
      }
      title = boss
          ? 'Bölüm Bossu'
          : listening
              ? 'Dinleme Modu'
              : challenge
                  ? 'Günlük Meydan'
                  : 'Antrenman';
    } else if (mixed) {
      // SRS-due first, then weak (stage<=1) and random seen words
      final dueIds = progress.srs.entries
          .where((e) => e.value.isDue)
          .map((e) => e.key)
          .toList();
      final weakIds = progress.srs.entries
          .where((e) => e.value.seen && e.value.stage <= 1)
          .map((e) => e.key)
          .toList()
        ..shuffle();
      final seenIds = progress.srs.keys.toList()..shuffle();
      ids = <String>{
        ...dueIds,
        ...weakIds.take(8),
        ...seenIds.take(8),
      }.toList()
        ..shuffle();
      ids = ids.take(15).toList();
      title = 'Karma Tekrar';
    } else {
      ids = progress.srs.entries
          .where((e) => e.value.isDue)
          .map((e) => e.key)
          .take(12)
          .toList();
      title = 'Tekrar';
    }
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Önce birkaç ders yapmalısın!')));
      return;
    }

    final words = await ds.entriesByIds(ids);
    if (words.isEmpty || !context.mounted) return;

    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LessonScreen(
            levelIndex: -1,
            reviewWords: words,
            title: title,
            legendary: boss,
            audioOnly: listening,
            challenge: challenge,
            seed: challenge
                ? DateTime.now()
                    .toIso8601String()
                    .substring(0, 10)
                    .hashCode
                : null)));
    onStarted?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final due = progress.dueCount;
    final mistakes = progress.mistakeIds().length;

    return Scaffold(
      appBar: AppBar(title: Text('Pratik Merkezi')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _modeCard(
          context,
          icon: Icons.psychology,
          color: AppTheme.purple,
          title: 'Tekrar',
          subtitle: due > 0
              ? '$due kelime sıraya girdi'
              : 'Bugünlük tekrar yok',
          badge: due > 0 ? '$due' : null,
          enabled: due > 0,
          onTap: () => _start(context, ref),
        ),
        _modeCard(
          context,
          icon: Icons.shuffle,
          color: AppTheme.blue,
          title: 'Karma Tekrar',
          subtitle: 'Sırası gelen + zayıf + rastgele karışık',
          enabled: progress.learnedCount >= 5,
          onTap: () => _start(context, ref, mixed: true),
        ),
        _modeCard(
          context,
          icon: Icons.fitness_center,
          color: AppTheme.blue,
          title: 'Antrenman',
          subtitle: 'En zayıf kelimelerinle çalış',
          enabled: progress.learnedCount > 0,
          onTap: () => _start(context, ref, practice: true),
        ),
        _modeCard(
          context,
          icon: Icons.hearing,
          color: AppTheme.violet,
          title: 'Dinleme Modu',
          subtitle: 'Sadece sesli sorular — gözün kapalı oyna',
          enabled: progress.learnedCount > 0,
          onTap: () => _start(context, ref, listening: true),
        ),
        _modeCard(
          context,
          icon: Icons.error_outline,
          color: AppTheme.red,
          title: 'Hata Günlüğü',
          subtitle: mistakes > 0
              ? '$mistakes kelime zorladı seni'
              : 'Henüz hatan yok — bravo!',
          enabled: mistakes > 0,
          onTap: () => _start(context, ref, mistakes: true),
        ),
        _modeCard(
          context,
          icon: Icons.workspace_premium,
          color: AppTheme.gold,
          title: 'Bölüm Bossu',
          subtitle: '3 kalp, en zor sorular, 24 kelime',
          enabled: progress.learnedCount >= 10,
          onTap: () => _start(context, ref, boss: true),
        ),
        _modeCard(
          context,
          icon: Icons.calendar_today,
          color: AppTheme.green,
          title: 'Günlük Meydan',
          subtitle: progress.challengeDoneToday
              ? 'Bugünkü skorun: ${progress.challengeBest}'
              : 'Bugüne özel quiz — herkesle aynı',
          enabled:
              progress.learnedCount >= 5 && !progress.challengeDoneToday,
          onTap: () => _start(context, ref, challenge: true),
        ),
        _modeCard(
          context,
          icon: Icons.timer,
          color: AppTheme.orange,
          title: 'Hızlı Tur',
          subtitle: progress.timeAttackBest > 0
              ? '60 saniye — rekor: ${progress.timeAttackBest} doğru'
              : '60 saniyede kaç doğru yaparsın?',
          enabled: progress.learnedCount >= 5,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const TimeAttackScreen())),
        ),
        _modeCard(
          context,
          icon: Icons.record_voice_over,
          color: AppTheme.red,
          title: 'Konuşma Pratiği',
          subtitle: 'Cümleyi dinle, sesli tekrarla, skor al',
          enabled: progress.learnedCount >= 3,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ShadowingScreen())),
        ),
        _modeCard(
          context,
          icon: Icons.mic,
          color: AppTheme.green,
          title: 'Sesli Telaffuz',
          subtitle: 'Kelimeyi dinle, aynısını söyle — STT doğrular',
          enabled: progress.learnedCount >= 5,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const WordSpeakingScreen())),
        ),
        _modeCard(
          context,
          icon: Icons.menu_book,
          color: AppTheme.purple,
          title: 'Mini Okuma',
          subtitle: 'Örnek cümlelerden kısa paragraf',
          enabled: true,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ReadingScreen())),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text('${progress.learnedCount} kelime öğrenildi',
              style: TextStyle(color: AppTheme.textMuted)),
        ),
      ]),
    );
  }

  Widget _modeCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    String? badge,
    required bool enabled,
    required VoidCallback onTap,
  }) =>
      Card(
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16)),
                        Text(subtitle,
                            style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12)),
                      ]),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(badge,
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800)),
                  )
                else
                  Icon(Icons.chevron_right, color: AppTheme.textMuted),
              ]),
            ),
          ),
        ),
      );
}
