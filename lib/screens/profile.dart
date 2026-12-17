import 'dart:convert';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../progress.dart';
import '../providers.dart';
import '../sfx.dart';
import '../theme.dart';
import '../tts.dart';
import '../widgets.dart';
import 'collection.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final tts = ref.read(ttsProvider);
    final goal = p.dailyGoal;
    final goalPct = (p.dailyXp / goal).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(title: Text('Profil')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          const CircleAvatar(
              radius: 36,
              backgroundColor: AppTheme.green,
              child: Icon(Icons.person, size: 40, color: Colors.white)),
          const SizedBox(width: 16),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Öğrenci',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text('${p.learnedCount} kelime öğrenildi',
                style: TextStyle(color: AppTheme.textMuted)),
          ]),
        ]),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Günlük Hedef',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: goalPct,
                      minHeight: 14,
                      backgroundColor: AppTheme.surfaceAlt,
                      valueColor:
                          const AlwaysStoppedAnimation(AppTheme.gold),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${p.dailyXp} / $goal puan',
                      style: TextStyle(color: AppTheme.textMuted)),
                ]),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          _statCard(Icons.local_fire_department, 'Seri', '${p.streak} gün',
              AppTheme.orange),
          _statCard(Icons.bolt, 'Toplam Puan', '${p.xp}', AppTheme.gold),
        ]),
        Row(children: [
          _statCard(Icons.flag, 'Seviye', '${p.completedLevels}',
              AppTheme.green),
          _statCard(Icons.replay, 'Bekleyen', '${p.dueCount}',
              AppTheme.purple),
        ]),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Son 7 gün — puan',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  SizedBox(height: 140, child: _XpChart(p: p)),
                ]),
          ),
        ),
        const SizedBox(height: 8),
        const SectionTitle('Çalışma Haritası'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _Heatmap(p: p),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _CefrDonut(p: p),
          ),
        ),
        const SizedBox(height: 8),
        const SectionTitle('Ayarlar'),
        Card(
          child: Column(children: [
        SwitchListTile(
          title: Text('İngiliz aksanı'),
          subtitle:
              Text(ref.watch(britishAccentProvider) ? 'en-GB' : 'en-US'),
          value: ref.watch(britishAccentProvider),
          onChanged: (v) {
            tts.setAccent(v);
            ref.read(britishAccentProvider.notifier).state = v;
          },
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        SwitchListTile(
          title: Text('Günlük hatırlatma'),
          subtitle: Text('Akşam 20:00 — hedef tamamlanmadıysa'),
          value: p.notifOn,
          onChanged: (v) async {
            p.setNotif(v);
            final n = ref.read(notificationProvider);
            await n.init();
            await n.syncReminder(p);
          },
        ),
        SwitchListTile(
          title: Text('Kelime düşüşü'),
          subtitle: Text(
              'Her 2 saatte bir kelime — kilit ekranında görünür'),
          value: p.wordNotif,
          onChanged: (v) async {
            p.setWordNotif(v);
            final n = ref.read(notificationProvider);
            final ds = ref.read(datasetReadyProvider).value!;
            await n.init();
            await n.syncWordDrops(ds, p);
          },
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        SwitchListTile(
          title: Text('Ses efektleri'),
          value: p.sfxOn,
          onChanged: (v) => p.setSfx(v),
        ),
        SwitchListTile(
          title: Text('Açık tema'),
          value: p.lightMode,
          onChanged: (v) => p.setLightMode(v),
        ),
        ListTile(
          leading: Icon(Icons.format_size, color: AppTheme.textMuted),
          title: Text('Yazı boyutu'),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 0.85, label: Text('A')),
                ButtonSegment(value: 1.0, label: Text('A+')),
                ButtonSegment(value: 1.2, label: Text('A++')),
              ],
              selected: {p.fontScale},
              onSelectionChanged: (s) => p.setFontScale(s.first),
            ),
          ),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ListTile(
          leading: Icon(Icons.record_voice_over,
              color: AppTheme.textMuted),
          title: Text('Seslendirmen'),
          subtitle: Text(
              '${TtsService.genderLabels[p.voiceGender] ?? ''} — ${TtsService.ageLabels[p.voiceAge] ?? ''}'),
          onTap: () => _pickVoice(context, ref),
        ),
        SwitchListTile(
          secondary: Icon(Icons.graphic_eq,
              color: AppTheme.textMuted),
          title: Text('Yüksek kalite ses'),
          subtitle: Text(p.onlineVoice
              ? 'Açık — internetle stüdyo kalitesi'
              : 'Kapalı — tamamen offline ses'),
          value: p.onlineVoice,
          onChanged: (v) {
            p.setOnlineVoice(v);
            ref.read(ttsProvider).onlineVoice = v;
          },
        ),
        ListTile(
          leading: Icon(Icons.music_note,
              color: AppTheme.textMuted),
          title: Text('Ortam sesi (odak)'),
          subtitle: Text(p.ambience.isEmpty
              ? 'Kapalı'
              : Sfx.ambienceNames[p.ambience] ?? ''),
          onTap: () => _pickAmbience(context, p, ref),
        ),
        ListTile(
          leading: Icon(Icons.lock_clock,
              color: AppTheme.textMuted),
          title: Text('Kilit ekranı kelimesi'),
          subtitle: Text('Ekranı açtığında kelime göster (deneysel)'),
          trailing: Switch(
            value: p.overlayOn,
            onChanged: (v) => _toggleOverlay(context, ref, v),
          ),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ListTile(
          leading: Icon(Icons.upload_file,
              color: AppTheme.textMuted),
          title: Text('İlerlemeyi yedekle'),
          subtitle: Text('JSON olarak paylaş/kaydet'),
          onTap: () => _exportProgress(context, ref),
        ),
        ListTile(
          leading: Icon(Icons.download,
              color: AppTheme.textMuted),
          title: Text('Yedeği geri yükle'),
          onTap: () => _importProgress(context, ref),
        ),
          ]),
        ),
        const SizedBox(height: 12),
        const SectionTitle('Paylaşım'),
        Card(
          child: Column(children: [
        ListTile(
          leading: Icon(Icons.collections_bookmark,
              color: AppTheme.textMuted),
          title: Text('Koleksiyon'),
          subtitle: Text(
              '${p.masteredCount} ustalaşmış / ${p.learnedCount} kart'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const CollectionScreen())),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ListTile(
          leading: Icon(Icons.local_fire_department,
              color: AppTheme.textMuted),
          title: Text('Seri kartını paylaş'),
          subtitle: Text('🔥 ${p.streak} gün — görsel olarak paylaş'),
          onTap: () => _shareStreak(context, p),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ListTile(
          leading: Icon(Icons.handshake_outlined,
              color: AppTheme.textMuted),
          title: Text('Arkadaş kodu'),
          subtitle: Text(p.friends.isEmpty
              ? 'Kodunu paylaş, ligde yarışın'
              : '${p.friends.length} arkadaş ligde'),
          onTap: () => _friendDialog(context, p),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ListTile(
          leading: Icon(Icons.favorite_border,
              color: AppTheme.textMuted),
          title: Text('Favori destesini paylaş'),
          subtitle: Text('${p.favorites.length} kelime — kod ile gönder/al'),
          onTap: () => _deckDialog(context, ref),
        ),
          ]),
        ),
        const SizedBox(height: 12),
        const SectionTitle('Hakkında'),
        Card(
          child: Column(children: [
        ListTile(
          leading: Icon(Icons.gavel, color: AppTheme.textMuted),
          title: Text('Hakkında & Lisanslar'),
          subtitle: Text('Veri kümesi: CC BY 4.0'),
          onTap: () => showAboutDialog(
            context: context,
            applicationName: 'Bilge',
            applicationVersion: '1.0.0',
            children: const [
              Text('Kelime veri kümesi, illüstrasyonlar ve ses '
                  'efektleri: Word Atlas contributors — CC BY 4.0 '
                  '(creativecommons.org/licenses/by/4.0). '
                  'İçerik bu uygulama için Türkçeye çevrilmiş ve '
                  'düzenlenmiştir.'),
              SizedBox(height: 12),
              Text(
                  'Ses motoru: Pocket TTS (MIT) + sherpa-onnx '
                  '(Apache-2.0). Yazı tipi: Nunito (SIL OFL 1.1). '
                  'İkonlar: Material Icons (Apache-2.0).'),
            ],
          ),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ListTile(
          leading: Icon(Icons.article_outlined,
              color: AppTheme.textMuted),
          title: Text('Açık kaynak lisansları'),
          onTap: () => showLicensePage(
              context: context, applicationName: 'Bilge'),
        ),
          ]),
        ),
      ]),
    );
  }

  /// Voice picker: gender x age grid with live preview.
  void _pickVoice(BuildContext context, WidgetRef ref) {
    final p = ref.read(progressProvider);
    final tts = ref.read(ttsProvider);
    String gender = p.voiceGender;
    String age = p.voiceAge;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          void apply({String? g, String? a}) {
            if (g != null) gender = g;
            if (a != null) age = a;
            tts.setVoice(gender: gender, age: age);
            setD(() {});
          }

          return SimpleDialog(
            title: const Text('Seslendirmen'),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 4),
                child: SegmentedButton<String>(
                  segments: [
                    for (final g in TtsService.genders)
                      ButtonSegment(
                          value: g,
                          label:
                              Text(TtsService.genderLabels[g]!),
                          icon: Icon(g == 'f'
                              ? Icons.female
                              : Icons.male)),
                  ],
                  selected: {gender},
                  onSelectionChanged: (s) =>
                      apply(g: s.first),
                ),
              ),
              for (final a in TtsService.ages)
                ListTile(
                  leading: Icon(
                    a == 'child'
                        ? Icons.child_care
                        : a == 'young'
                            ? Icons.face
                            : a == 'adult'
                                ? Icons.person
                                : Icons.elderly,
                    color: age == a
                        ? AppTheme.green
                        : AppTheme.textMuted,
                  ),
                  title: Text(TtsService.ageLabels[a]!),
                  trailing: IconButton(
                    icon: const Icon(
                        Icons.play_circle_outline,
                        color: AppTheme.blue),
                    onPressed: () {
                      apply(a: a);
                      tts.speak(
                          'Hello! Let\'s learn English together.');
                    },
                  ),
                  selected: age == a,
                  onTap: () {
                    p.setVoice(gender: gender, age: a);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  void _pickAmbience(
      BuildContext context, ProgressStore p, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Ortam sesi',
                style:
                    TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                label: Text('Kapalı'),
                selected: p.ambience.isEmpty,
                onSelected: (_) {
                  p.setAmbience('');
                  ref.read(sfxProvider).setAmbience(null);
                  Navigator.pop(ctx);
                },
              ),
              for (final e in Sfx.ambienceNames.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: p.ambience == e.key,
                  onSelected: (_) {
                    p.setAmbience(e.key);
                    ref.read(sfxProvider).setAmbience(e.key);
                    Navigator.pop(ctx);
                  },
                ),
            ]),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Future<void> _toggleOverlay(
      BuildContext context, WidgetRef ref, bool v) async {
    final p = ref.read(progressProvider);
    p.setOverlayOn(v);
    try {
      final n = ref.read(notificationProvider);
      final ds = ref.read(datasetReadyProvider).value!;
      await n.syncOverlay(ds, p);
      if (v && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'İlk kullanımda "diğer uygulamalar üzerinde göster" izni istenir')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Bu özellik şu an sadece Android\'de')));
      }
    }
  }

  Future<void> _exportProgress(
      BuildContext context, WidgetRef ref) async {
    final p = ref.read(progressProvider);
    final json = const JsonEncoder.withIndent('  ').convert(p.toJson());
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile.fromData(utf8.encode(json),
            mimeType: 'application/json', name: 'bilge-yedek.json')
      ],
      text: 'Bilge ilerleme yedeği',
    ));
  }

  Future<void> _importProgress(
      BuildContext context, WidgetRef ref) async {
    final file = await FilePicker.pickFile(
        type: FileType.custom, allowedExtensions: ['json']);
    if (file == null) return;
    final json = utf8.decode(await file.readAsBytes());
    if (!context.mounted) return;
    try {
      ref.read(progressProvider).importJson(
          Map<String, dynamic>.from(jsonDecode(json) as Map));
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yedek geri yüklendi')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dosya okunamadı')));
    }
  }

  Future<void> _shareStreak(
      BuildContext context, ProgressStore p) async {
    final key = GlobalKey();
    await showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RepaintBoundary(key: key, child: _streakCard(p)),
          const SizedBox(height: 14),
          DuoButton(
            color: AppTheme.blue,
            onPressed: () async {
              final boundary = key.currentContext!.findRenderObject()
                  as RenderRepaintBoundary;
              final img = await boundary.toImage(pixelRatio: 3);
              final bytes =
                  (await img.toByteData(format: ui.ImageByteFormat.png))!
                      .buffer
                      .asUint8List();
              await SharePlus.instance.share(ShareParams(
                files: [
                  XFile.fromData(bytes,
                      mimeType: 'image/png', name: 'bilge-seri.png')
                ],
                text: '🔥 ${p.streak} gün seri #Bilge',
              ));
            },
            child: const Text('Paylaş',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
          ),
        ]),
      ),
    );
  }

  Widget _streakCard(ProgressStore p) => Container(
        width: 300,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF1B2233), Color(0xFF0E1621)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/icon/icon.png', width: 64, height: 64,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.public, size: 64)),
          const SizedBox(height: 10),
          const Text('Bilge',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Text('🔥 ${p.streak} gün',
              style: const TextStyle(
                  color: Color(0xFFFF9600),
                  fontSize: 34,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(
              '${p.xp} puan • ${p.masteredCount} ustalaşmış kelime • '
              '${p.completedLevels} seviye',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF8FA3B0))),
        ]),
      );

  /// Friend codes: `BG1F:name:weeklyXp` — backend-free league.
  Future<void> _friendDialog(
      BuildContext context, ProgressStore p) async {
    final ctrl = TextEditingController();
    final myCode = 'BG1F:Ben:${p.weekXp}';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Arkadaş kodu'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          SelectableText('Senin kodun:\n$myCode',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            decoration: const InputDecoration(
                labelText: 'Arkadaşının kodu',
                hintText: 'BG1F:İsim:123'),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () async {
                await SharePlus.instance.share(
                    ShareParams(text: 'Bilge arkadaş kodum: $myCode'));
              },
              child: const Text('Kodumu paylaş')),
          FilledButton(
              onPressed: () {
                final parts = ctrl.text.trim().split(':');
                if (parts.length == 3 &&
                    parts[0] == 'BG1F' &&
                    int.tryParse(parts[2]) != null) {
                  p.addFriend(parts[1], int.parse(parts[2]));
                  Navigator.of(ctx).pop();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Kod anlaşılamadı')));
                }
              },
              child: const Text('Ekle')),
        ],
      ),
    );
  }

  /// Deck codes: `BG1D:id1,id2,...` — share a favorites deck.
  Future<void> _deckDialog(
      BuildContext context, WidgetRef ref) async {
    final p = ref.read(progressProvider);
    final ctrl = TextEditingController();
    final myCode = 'BG1D:${p.favorites.join(',')}';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deste kodu'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (p.favorites.isEmpty)
            const Text('Favori desten boş — önce sözlükte ❤️ ekle')
          else
            SelectableText(
                '${p.favorites.length} kelimelik kodun hazır',
                textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            decoration: const InputDecoration(
                labelText: 'Deste kodu', hintText: 'BG1D:...'),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: p.favorites.isEmpty
                  ? null
                  : () async {
                      await SharePlus.instance.share(ShareParams(
                          text: 'Bilge destem: $myCode'));
                    },
              child: const Text('Kodumu paylaş')),
          FilledButton(
              onPressed: () async {
                final code = ctrl.text.trim();
                if (!code.startsWith('BG1D:')) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Kod anlaşılamadı')));
                  return;
                }
                final ds = ref.read(datasetReadyProvider).value!;
                final ids = code.substring(5).split(',');
                var added = 0;
                for (final id in ids) {
                  if (id.isNotEmpty &&
                      (await ds.entryById(id)) != null) {
                    p.favorites.add(id);
                    added++;
                  }
                }
                p.persistFavorites();
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('$added kelime favorilere eklendi')));
                }
              },
              child: const Text('Al')),
        ],
      ),
    );
  }

  Widget _statCard(
          IconData icon, String label, String value, Color color) =>
      Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Icon(icon, color: color, size: 30),
              const SizedBox(height: 6),
              Text(value,
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              Text(label, style: TextStyle(color: AppTheme.textMuted)),
            ]),
          ),
        ),
      );
}

/// GitHub-style yearly heatmap from xpHistory.
class _Heatmap extends StatelessWidget {
  final ProgressStore p;
  const _Heatmap({required this.p});

  @override
  Widget build(BuildContext context) {
    const weeks = 15;
    final today = DateTime.now();
    final maxXp = p.xpHistory.values.fold<int>(
        1, (m, v) => v > m ? v : m);
    final cells = <Widget>[];
    // newest week at the right edge
    for (var w = weeks - 1; w >= 0; w--) {
      final col = <Widget>[];
      for (var d = 0; d < 7; d++) {
        final day = today
            .subtract(Duration(days: w * 7 + (today.weekday - 1 - d)));
        final key = day.toIso8601String().substring(0, 10);
        final xp = p.xpHistory[key] ?? 0;
        final future = day.isAfter(today);
        final t = future ? 0.0 : (xp / maxXp);
        col.add(Container(
          width: 14,
          height: 14,
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: future
                ? AppTheme.surface
                : xp == 0
                    ? AppTheme.surfaceAlt
                    : Color.lerp(AppTheme.surfaceAlt, AppTheme.green,
                        0.35 + t * 0.65),
            borderRadius: BorderRadius.circular(3),
          ),
        ));
      }
      cells.add(Column(children: col));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Son 15 hafta',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Row(children: cells),
      ),
      const SizedBox(height: 6),
      Row(children: [
        const Spacer(),
        Text('Az',
            style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
        const SizedBox(width: 4),
        for (final t in [0.0, 0.33, 0.66, 1.0])
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(left: 2),
            decoration: BoxDecoration(
              color: t == 0
                  ? AppTheme.surfaceAlt
                  : Color.lerp(AppTheme.surfaceAlt, AppTheme.green,
                      0.35 + t * 0.65),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        const SizedBox(width: 4),
        Text('Çok',
            style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
      ]),
    ]);
  }
}

/// CEFR mastery donut: learned share per band.
class _CefrDonut extends ConsumerWidget {
  final ProgressStore p;
  const _CefrDonut({required this.p});

  static const _colors = [
    AppTheme.green, AppTheme.blue, AppTheme.purple,
    AppTheme.orange, AppTheme.red, AppTheme.violet,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ds = ref.watch(datasetReadyProvider).value!;
    final sections = <PieChartSectionData>[];
    final legend = <Widget>[];
    var hasData = false;
    for (var i = 0; i < ds.cefr.length; i++) {
      final total = ds.words.where((w) => w.cefrIndex == i).length;
      final learned = ds.words
          .where((w) => (p.srs[w.id]?.seen ?? false) && w.cefrIndex == i)
          .length;
      final pct = total == 0 ? 0.0 : learned / total * 100;
      if (learned > 0) hasData = true;
      sections.add(PieChartSectionData(
        value: learned.toDouble(),
        color: _colors[i % _colors.length],
        radius: 14,
        showTitle: false,
      ));
      legend.add(Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                color: _colors[i % _colors.length],
                borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text('${ds.cefr[i]} %${pct.round()}',
            style:
                TextStyle(fontSize: 11, color: AppTheme.textMuted)),
      ]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('CEFR dağılımı — öğrenilenler',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      const SizedBox(height: 10),
      Row(children: [
        SizedBox(
          width: 110,
          height: 110,
          child: hasData
              ? PieChart(PieChartData(
                  sections: sections, centerSpaceRadius: 30))
              : Center(
                  child: Text('Veri yok',
                      style: TextStyle(
                          color: AppTheme.textMuted, fontSize: 11))),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
              spacing: 12, runSpacing: 6, children: legend),
        ),
      ]),
    ]);
  }
}

class _XpChart extends StatelessWidget {
  final ProgressStore p;
  const _XpChart({required this.p});

  @override
  Widget build(BuildContext context) {
    final series = p.xpSeries(days: 7);
    final maxV = series.fold<int>(0, (m, e) => e.$2 > m ? e.$2 : m);
    return BarChart(
      BarChartData(
        maxY: (maxV == 0 ? 10 : maxV * 1.2).toDouble(),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(series[v.toInt()].$1,
                    style: TextStyle(
                        fontSize: 9, color: AppTheme.textMuted)),
              ),
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
              '${r.toY.round()} puan',
              TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < series.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: series[i].$2.toDouble(),
                color: AppTheme.gold,
                width: 16,
                borderRadius: BorderRadius.circular(5),
              ),
            ]),
        ],
      ),
    );
  }
}
