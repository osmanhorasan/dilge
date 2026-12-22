import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../progress.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets.dart';

/// Quests + Shop + Achievements + fake League (Duolingo quests tab).
class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text('Görevler'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(children: [
              Icon(Icons.diamond, color: AppTheme.blue, size: 22),
              const SizedBox(width: 4),
              Text('${p.gems}',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ]),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const SectionTitle('Günlük Görevler'),
        for (final q in p.quests) _questTile(q, ref),
        const SizedBox(height: 16),
        const SectionTitle('Mağaza'),
        _shopTile(
          icon: Icons.ac_unit,
          color: AppTheme.blue,
          title: 'Seri Dondurucu',
          subtitle: 'Bir gün atlarsan serin bozulmaz (${p.streakFreezes} adet)',
          price: 50,
          onBuy: () => p.buyStreakFreeze(),
          gems: p.gems,
        ),
        _shopTile(
          icon: Icons.electric_bolt,
          color: AppTheme.gold,
          title: '2x Puan Desteği',
          subtitle: 'Sonraki dersin bitiş bonusu 2 katına çıkar',
          price: 30,
          onBuy: () => p.buyXpBoost(),
          gems: p.gems,
        ),
        const SizedBox(height: 8),
        _themeShopRow(p),
        const SizedBox(height: 16),
        const SectionTitle('Haftalık Lig'),
        if (p.friends.isNotEmpty) _duels(p),
        _league(p),
        const SizedBox(height: 16),
        const SectionTitle('Başarımlar'),
        _achievements(p),
        const SizedBox(height: 40),
      ]),
    );
  }

  Widget _questTile(dynamic quest, WidgetRef ref) {
    final pct = (quest.progress / quest.target).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(Icons.task_alt, color: AppTheme.green, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(quest.title, style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  backgroundColor: AppTheme.surfaceAlt,
                  valueColor:
                      const AlwaysStoppedAnimation(AppTheme.green),
                ),
              ),
              const SizedBox(height: 2),
              Text('${quest.progress}/${quest.target}',
                  style: TextStyle(
                      fontSize: 11, color: AppTheme.textMuted)),
            ]),
          ),
          const SizedBox(width: 12),
          quest.done
              ? SizedBox(
                  width: 76,
                  child: DuoButton(
                    height: 38,
                    color: quest.claimed
                        ? AppTheme.surfaceAlt
                        : AppTheme.gold,
                    shadowColor: quest.claimed
                        ? AppTheme.border
                        : const Color(0xFFCC9E00),
                    padding: EdgeInsets.zero,
                    onPressed: quest.claimed
                        ? null
                        : () => ref
                            .read(progressProvider)
                            .claimQuest(quest.id),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.diamond,
                              size: 15, color: Colors.white),
                          Text(' +${quest.reward}',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13)),
                        ]),
                  ),
                )
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.diamond,
                      size: 16, color: AppTheme.blue),
                  Text(' ${quest.reward}',
                      style:
                          TextStyle(color: AppTheme.textMuted)),
                ]),
        ]),
      ),
    ).animate().fadeIn();
  }

  Widget _shopTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required int price,
    required VoidCallback onBuy,
    required int gems,
  }) {
    final afford = gems >= price;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                          height: 1.3)),
                ]),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 76,
            child: DuoButton(
              height: 38,
              color: afford ? AppTheme.blue : AppTheme.surfaceAlt,
              shadowColor: afford ? null : AppTheme.border,
              padding: EdgeInsets.zero,
              onPressed: afford ? onBuy : null,
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.diamond,
                        size: 15, color: Colors.white),
                    Text(' $price',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13)),
                  ]),
            ),
          ),
        ]),
      ),
    );
  }

  /// Purchasable theme packs + picker for owned themes.
  Widget _themeShopRow(dynamic p) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Temalar',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Row(children: [
                for (var i = 0; i < AppTheme.themePacks.length; i++) ...[
                  Expanded(
                    child: _themeCell(p, i),
                  ),
                  if (i < AppTheme.themePacks.length - 1)
                    const SizedBox(width: 8),
                ],
              ]),
            ]),
      ),
    );
  }

  Widget _themeCell(dynamic p, int i) {
    final owned = p.themesOwned.contains(i);
    final active = p.themeId == i;
    final (name, color) = AppTheme.themePacks[i];
    final price = ProgressStore.themePrices[i] ?? 0;
    return InkWell(
      onTap: () {
        if (active) return;
        if (owned) {
          p.setTheme(i);
        } else {
          p.buyTheme(i);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: active
              ? color.withValues(alpha: 0.18)
              : AppTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: active ? color : AppTheme.border, width: 2),
        ),
        child: Column(children: [
          Container(
            width: 26,
            height: 26,
            decoration:
                BoxDecoration(color: color, shape: BoxShape.circle),
            child: active
                ? Icon(Icons.check,
                    color: Colors.white, size: 16)
                : owned
                    ? null
                    : Icon(Icons.lock,
                        color: Colors.white, size: 14),
          ),
          const SizedBox(height: 6),
          Text(name,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700)),
          Text(
            owned
                ? (active ? 'Aktif' : 'Seç')
                : '💎 $price',
            style: TextStyle(
                fontSize: 10, color: AppTheme.textMuted),
          ),
        ]),
      ),
    );
  }

  /// Friend head-to-head: who's ahead this week + how to refresh.
  Widget _duels(dynamic p) {
    final duels = p.friendDuels();
    return Card(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            Icon(Icons.handshake_outlined,
                size: 16, color: AppTheme.textMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Arkadaş Meydan Okuması',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted)),
            ),
          ]),
        ),
        for (final (name, fxp, diff) in duels)
          ListTile(
            dense: true,
            leading: Icon(
                diff >= 0 ? Icons.emoji_events : Icons.trending_down,
                color: diff >= 0 ? AppTheme.gold : AppTheme.red,
                size: 20),
            title: Text(name,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Onlar: $fxp puan',
                style: TextStyle(
                    fontSize: 11, color: AppTheme.textMuted)),
            trailing: Text(
              diff == 0
                  ? 'Berabere'
                  : diff > 0
                      ? '+$diff öndesin'
                      : '${diff.abs()} geridesin',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: diff >= 0 ? AppTheme.green : AppTheme.red),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text(
            'Puanlar arkadaşının paylaştığı son kod anlık görüntüsü — '
            'güncel kodu Profil → Arkadaş kodundan tekrar ekle.',
            style:
                TextStyle(fontSize: 10, color: AppTheme.textMuted),
          ),
        ),
      ]),
    );
  }

  Widget _league(dynamic p) {
    final rows = p.league();
    return Card(
      child: Column(children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            color:
                rows[i].$3 ? AppTheme.green.withValues(alpha: 0.15) : null,
            child: ListTile(
              dense: true,
              leading: SizedBox(
                  width: 28,
                  child: Text('${i + 1}.',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: i < 3 ? AppTheme.gold : AppTheme.textMuted))),
              title: Text(rows[i].$1,
                  style: TextStyle(
                      fontWeight:
                          rows[i].$3 ? FontWeight.w800 : FontWeight.normal)),
              trailing: Text('${rows[i].$2} puan',
                  style: TextStyle(color: AppTheme.textMuted)),
            ),
          ),
      ]),
    );
  }

  Widget _achievements(dynamic p) {
    final list = p.achievements();
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final (a, unlocked) in list)
          Card(
            color: unlocked ? AppTheme.surface : AppTheme.surfaceAlt,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                        unlocked ? Icons.emoji_events : Icons.lock_outline,
                        color:
                            unlocked ? AppTheme.gold : AppTheme.textMuted,
                        size: 30),
                    const SizedBox(height: 6),
                    Text(a.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    Text(a.desc,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 9, color: AppTheme.textMuted)),
                  ]),
            ),
          ),
      ],
    );
  }
}
