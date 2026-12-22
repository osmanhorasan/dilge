import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../dataset.dart';
import '../progress.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets.dart';
import 'lesson.dart';
import 'placement.dart';
import 'quests.dart';

/// Duolingo-style level map: 6 CEFR worlds, winding path of level nodes.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const worldColors = [
    AppTheme.green, // A1
    AppTheme.blue, // A2
    AppTheme.purple, // B1
    AppTheme.orange, // B2
    AppTheme.red, // C1
    AppTheme.violet, // C2
  ];
  static const worldIcons = [
    Icons.spa, // A1
    Icons.directions_walk, // A2
    Icons.trending_up, // B1
    Icons.business_center, // B2
    Icons.school, // C1
    Icons.military_tech, // C2
  ];
  static const worldNames = [
    'Temeller', 'Günlük Yaşam', 'Orta Yol',
    'İleri Adımlar', 'Akıcılık', 'Ustalık',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ds = ref.watch(datasetReadyProvider).value!;
    final progress = ref.watch(progressProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            title: Row(children: [
              GestureDetector(
                onTap: () {},
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.surfaceAlt,
                  child: ClipOval(
                    child: Image.asset('assets/icon/icon.png',
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                            Icons.public, size: 20)),
                  ),
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleXY(begin: 1, end: 1.06, duration: 1600.ms),
              const SizedBox(width: 8),
              Text('Bilge',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ]),
            actions: [
              StatPill(
                  icon: Icons.local_fire_department,
                  color: AppTheme.orange,
                  label: '${progress.streak}'),
              StatPill(
                  icon: Icons.diamond,
                  color: AppTheme.blue,
                  label: '${progress.gems}',
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const QuestsScreen()))),
              StatPill(
                  icon: Icons.bolt,
                  color: AppTheme.gold,
                  label: '${progress.xp}'),
              IconButton(
                icon: Icon(Icons.card_giftcard,
                    color: AppTheme.purple),
                tooltip: 'Görevler',
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const QuestsScreen())),
              ),
              IconButton(
                icon: Icon(Icons.speed, color: AppTheme.textMuted),
                tooltip: 'Seviye testi',
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const PlacementScreen())),
              ),
              const SizedBox(width: 4),
            ],
          ),
          if (!progress.placementDone)
            SliverToBoxAdapter(
              child: Card(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                color: AppTheme.blue.withValues(alpha: 0.15),
                child: ListTile(
                  leading: Icon(Icons.speed, color: AppTheme.blue),
                  title: Text('Seviyeni ölç',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '2 dakikalık testle doğru yerden başla'),
                  trailing: Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const PlacementScreen())),
                ),
              ),
            ),
          if (progress.streakAtRisk)
            SliverToBoxAdapter(child: _streakCard(context, progress)),
          for (var w = 0; w < ds.cefr.length; w++) ...[
            _worldHeader(ds, w, progress),
            _worldPath(ds, w, progress),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }

  /// Streak-at-risk banner: series is alive but today isn't done yet.
  Widget _streakCard(BuildContext context, ProgressStore p) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      color: AppTheme.orange.withValues(alpha: 0.12),
      child: ListTile(
        leading: Icon(Icons.local_fire_department,
            color: AppTheme.orange, size: 32),
        title: Text('Serin ${p.streak} günde!',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(p.streakFreezes > 0
            ? 'Bugün dersini tamamla — ${p.streakFreezes} dondurma yedeğin var'
            : 'Bugün dersini tamamla, serin devam etsin'),
        trailing: TextButton(
          onPressed: () => _freezeSheet(context, p),
          child: const Text('Seri Dondur'),
        ),
      ),
    );
  }

  void _freezeSheet(BuildContext context, ProgressStore p) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text('Seri Dondurma',
                style:
                    TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Dondurma, bir gün ders yapamadığında serini korur. '
              'Ders tamamladığında otomatik kullanılır.\n\n'
              'Sende ${p.streakFreezes} adet var. Yeni dondurma: ${ProgressStore.freezePrice} puan',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.ac_unit),
                label: Text('Dondurma Al — ${ProgressStore.freezePrice} puan'),
                onPressed: p.gems >= ProgressStore.freezePrice
                    ? () {
                        if (p.buyStreakFreeze()) {
                          Navigator.pop(ctx);
                        }
                      }
                    : null,
              ),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Widget _worldHeader(
      DatasetService ds, int cefrIndex, ProgressStore progress) {
    final color = worldColors[cefrIndex % worldColors.length];
    final levels =
        ds.levels.where((l) => l.cefrIndex == cefrIndex).toList();
    final done =
        levels.where((l) => progress.levels[l.index]?.completed ?? false).length;
    final pct = levels.isEmpty ? 0.0 : done / levels.length;
    return SliverToBoxAdapter(
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 14)
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(worldIcons[cefrIndex % worldIcons.length],
                  color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(ds.cefr[cefrIndex],
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900)),
                      const SizedBox(width: 8),
                      Text(worldNames[cefrIndex % worldNames.length],
                          style: TextStyle(
                              color: Colors.white70, fontSize: 14)),
                    ]),
                    Text('$done/${levels.length} seviye tamamlandı',
                        style: TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ]),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('%${(pct * 100).round()}',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.3),
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
        ]),
      ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.1),
    );
  }

  Widget _worldPath(DatasetService ds, int cefrIndex, ProgressStore progress) {
    final levels =
        ds.levels.where((l) => l.cefrIndex == cefrIndex).toList();
    // first unlocked-but-not-completed node pulses = "next up"
    final nextIdx = levels.indexWhere(
        (l) => !(progress.levels[l.index]?.completed ?? false));
    const offsets = [0.0, -0.35, -0.5, -0.35, 0.0, 0.35, 0.5, 0.35];

    // Group levels into chapters of 5 with a small section divider —
    // the Duolingo-style "path sections" feel.
    // (level, levelOrdinal) for nodes; (null, chapterNo) for headers.
    final items = <(LevelInfo?, int)>[];
    var ord = 0;
    for (var g = 0, i = 0; i < levels.length; g++, i += 5) {
      if (g > 0) items.add((null, g));
      for (var j = i; j < i + 5 && j < levels.length; j++) {
        items.add((levels[j], ord++));
      }
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, i) {
          final (level, tag) = items[i];
          if (level == null) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
              child: Row(children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                      color: worldColors[
                              cefrIndex % worldColors.length]
                          .withValues(alpha: 0.6),
                      shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text('Bölüm ${tag + 1}',
                    style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6)),
              ]),
            );
          }
          final i2 = tag;
          final state = progress.levels[level.index];
          final unlocked = progress.isLevelUnlocked(level.index);
          final isNext = unlocked && i2 == nextIdx;
          return Align(
            alignment:
                Alignment(offsets[i2 % offsets.length], 0),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: _LevelNode(
                level: level,
                stars: state?.stars ?? 0,
                completed: state?.completed ?? false,
                unlocked: unlocked,
                pulse: isNext,
                color: worldColors[cefrIndex % worldColors.length],
                onTap: unlocked
                    ? () => _levelTap(context, level)
                    : null,
              ),
            ),
          );
        },
        childCount: items.length,
      ),
    );
  }

  void _levelTap(BuildContext context, LevelInfo level) {
    final done = ProviderScope.containerOf(context, listen: false)
        .read(progressProvider)
        .levels[level.index]
        ?.completed ?? false;
    void open({bool legendary = false}) => Navigator.of(context).push(
        MaterialPageRoute(
            builder: (_) =>
                LessonScreen(levelIndex: level.index, legendary: legendary)));

    if (!done) {
      open();
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            _sheetOption(
              icon: Icons.replay,
              color: AppTheme.green,
              title: 'Tekrar Et',
              subtitle: 'Normal ders — kolay pratik',
              onTap: () {
                Navigator.pop(ctx);
                open();
              },
            ),
            const SizedBox(height: 10),
            _sheetOption(
              icon: Icons.workspace_premium,
              color: AppTheme.gold,
              title: 'Efsane Modu',
              subtitle: '3 kalp, sadece zor sorular',
              onTap: () {
                Navigator.pop(ctx);
                open(legendary: true);
              },
            ),
          ]),
        ),
      ),
    );
  }

  Widget _sheetOption({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    Text(subtitle,
                        style: TextStyle(
                            color: AppTheme.textMuted, fontSize: 12)),
                  ]),
            ),
            Icon(Icons.chevron_right, color: AppTheme.textMuted),
          ]),
        ),
      );
}

class _LevelNode extends StatelessWidget {
  final LevelInfo level;
  final int stars;
  final bool completed;
  final bool unlocked;
  final bool pulse;
  final Color color;
  final VoidCallback? onTap;

  const _LevelNode({
    required this.level,
    required this.stars,
    required this.completed,
    required this.unlocked,
    required this.pulse,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = unlocked ? color : AppTheme.surfaceAlt;
    Widget node = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border(
              bottom: BorderSide(
                  color: Colors.black.withValues(alpha: 0.25), width: 5)),
          boxShadow: unlocked
              ? [BoxShadow(color: bg.withValues(alpha: 0.45), blurRadius: 10)]
              : null,
        ),
        child: Icon(
          !unlocked
              ? Icons.lock
              : completed
                  ? Icons.check
                  : Icons.star,
          color: unlocked ? Colors.white : AppTheme.textMuted,
          size: 32,
        ),
      ),
    );
    if (pulse) {
      node = node
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .scaleXY(begin: 1.0, end: 1.08, duration: 900.ms)
          .then()
          .shimmer(duration: 1200.ms, color: Colors.white24);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        node,
        const SizedBox(height: 4),
        if (stars > 0)
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++)
              Icon(Icons.star,
                  size: 14,
                  color: i < stars ? AppTheme.gold : AppTheme.border),
          ])
        else
          Text('${level.length} kelime',
              style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
      ],
    );
  }
}
