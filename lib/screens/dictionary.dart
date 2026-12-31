import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import 'lesson.dart';

const _stageIcons = [
  null, // unseen
  Icons.eco_outlined, // tohum
  Icons.grass, // filiz
  Icons.local_florist, // ustalaşmış
];
final _stageColors = [
  AppTheme.textMuted,
  AppTheme.green,
  AppTheme.blue,
  AppTheme.gold,
];
const _stageLabels = ['Yeni', 'Tohum', 'Filiz', 'Ustalaşmış'];

/// Folds Turkish diacritics so 's' matches 'ş', 'i' matches 'ı'...
String _fold(String s) {
  const m = {
    'ş': 's', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ü': 'u', 'ç': 'c',
    'Ş': 's', 'Ğ': 'g', 'Ö': 'o', 'Ü': 'u', 'Ç': 'c', 'İ': 'i',
  };
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(m[ch] ?? ch);
  }
  return b.toString();
}

/// True if strings differ by at most [max] edits (early-exit DP).
bool _lev(String a, String b, int max) {
  if ((a.length - b.length).abs() > max) return false;
  var prev = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    var cur = List.filled(b.length + 1, 0)..[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      ].reduce((x, y) => x < y ? x : y);
      if (cur[j] < rowMin) rowMin = cur[j];
    }
    if (rowMin > max) return false;
    prev = cur;
  }
  return prev[b.length] <= max;
}

class DictionaryScreen extends ConsumerStatefulWidget {
  const DictionaryScreen({super.key});

  @override
  ConsumerState<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends ConsumerState<DictionaryScreen> {
  String _query = '';
  int? _cefrFilter;
  int? _topicFilter;
  bool _dueOnly = false;
  bool _favOnly = false;

  @override
  Widget build(BuildContext context) {
    final ds = ref.watch(datasetReadyProvider).value!;
    final progress = ref.watch(progressProvider);
    final q = _fold(_query.trim());

    final filtered = ds.words.where((w) {
      if (q.isNotEmpty) {
        final wf = _fold(w.word);
        final zf = _fold(w.zh);
        final hit = wf.contains(q) ||
            zf.contains(q) ||
            // typo tolerance: 1 edit on 4+ char queries
            (q.length >= 4 &&
                (_lev(q, wf, 1) || (zf.length <= 20 && _lev(q, zf, 1))));
        if (!hit) return false;
      }
      if (_cefrFilter != null && w.cefrIndex != _cefrFilter) return false;
      if (_topicFilter != null && w.topicIndex != _topicFilter) return false;
      if (_dueOnly && !(progress.srs[w.id]?.isDue ?? false)) return false;
      if (_favOnly && !progress.favorites.contains(w.id)) return false;
      return true;
    }).toList();

    final canLesson =
        (_topicFilter != null || _favOnly || _cefrFilter != null || _dueOnly) &&
            filtered.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: Text('Sözlük')),
      floatingActionButton: canLesson
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.green,
              icon: Icon(Icons.school),
              label: Text('Ders Yap'),
              onPressed: () => _startLesson(filtered),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SearchBar(
            hintText: 'Kelime ara (EN / TR)...',
            leading: Icon(Icons.search),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  avatar: Icon(Icons.replay, size: 16),
                  label: Text('Tekrar'),
                  selected: _dueOnly,
                  onSelected: (s) => setState(() => _dueOnly = s),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  avatar: Icon(Icons.favorite, size: 16),
                  label: Text('Favoriler'),
                  selected: _favOnly,
                  onSelected: (s) => setState(() => _favOnly = s),
                ),
              ),
              for (var i = 0; i < ds.cefr.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(ds.cefr[i]),
                    selected: _cefrFilter == i,
                    onSelected: (s) =>
                        setState(() => _cefrFilter = s ? i : null),
                  ),
                ),
              for (var i = 0; i < ds.topics.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(ds.topics[i][1]),
                    selected: _topicFilter == i,
                    onSelected: (s) =>
                        setState(() => _topicFilter = s ? i : null),
                  ),
                ),
            ],
          ),
        ),
        if (_topicFilter != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 90,
                width: double.infinity,
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset(
                    'assets/brand/topic-${ds.topics[_topicFilter!][0]}.webp',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                        color: AppTheme.surfaceAlt),
                  ),
                  Container(
                    alignment: Alignment.bottomLeft,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.6),
                        ],
                      ),
                    ),
                    child: Text(ds.topics[_topicFilter!][1],
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16)),
                  ),
                ]),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
              alignment: Alignment.centerLeft,
              child: Text('${filtered.length} kelime',
                  style: TextStyle(color: AppTheme.textMuted))),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/brand/empty.webp',
                            height: 140,
                            errorBuilder: (_, _, _) =>
                                Icon(Icons.search_off,
                                    size: 80,
                                    color: AppTheme.textMuted)),
                        const SizedBox(height: 10),
                        Text('Sonuç yok',
                            style: TextStyle(
                                color: AppTheme.textMuted)),
                      ]),
                )
              : ListView.builder(
            itemCount: filtered.length > 500 ? 500 : filtered.length,
            itemBuilder: (context, i) {
              final w = filtered[i];
              final stage = progress.srs[w.id]?.stage ?? 0;
              final icon = _stageIcons[stage];
              final fav = progress.favorites.contains(w.id);
              return ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: Stack(fit: StackFit.expand, children: [
                      Image.asset('assets/img/${w.id}.webp',
                          fit: BoxFit.cover,
                          cacheWidth: 104,
                          errorBuilder: (_, _, _) => Container(
                              color: AppTheme.surfaceAlt,
                              child: Icon(Icons.image,
                                  color: AppTheme.textMuted, size: 20))),
                      Positioned(
                        left: 2,
                        bottom: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(ds.cefr[w.cefrIndex],
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                        ),
                      ),
                    ]),
                  ),
                ),
                title: Text(w.word,
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(w.zh,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null)
                    Icon(icon, color: _stageColors[stage], size: 20),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () =>
                        ref.read(progressProvider).toggleFavorite(w.id),
                    child: Icon(
                      fav ? Icons.favorite : Icons.favorite_border,
                      size: 20,
                      color: fav ? AppTheme.red : AppTheme.textMuted,
                    ),
                  ),
                ]),
                onTap: () => _openDetail(w.id),
              );
            },
          ),
        ),
      ]),
    );
  }

  Future<void> _startLesson(List<WordSummary> filtered) async {
    final ds = ref.read(datasetReadyProvider).value!;
    final ids = (List.of(filtered)..shuffle()).take(20).map((w) => w.id);
    final entries = await ds.entriesByIds(ids);
    if (entries.isEmpty || !mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LessonScreen(
            levelIndex: -1, reviewWords: entries, title: 'Özel Ders')));
  }

  Future<void> _openDetail(String id) async {
    final ds = ref.read(datasetReadyProvider).value!;
    final entry = await ds.entryById(id);
    if (entry == null || !mounted) return;
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => WordDetailScreen(entry: entry)));
  }
}

/// Full word card: image, senses, examples, collocations, family, syn/ant, tip.
class WordDetailScreen extends ConsumerStatefulWidget {
  final WordEntry entry;
  const WordDetailScreen({super.key, required this.entry});

  @override
  ConsumerState<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends ConsumerState<WordDetailScreen> {
  final _boundary = GlobalKey();
  final _speech = SpeechToText();
  late final TextEditingController _noteCtrl;
  bool _listening = false;
  String _heard = '';
  bool? _spokenOk;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(
        text: ref.read(progressProvider).notes[widget.entry.id] ?? '');
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _speech.stop();
    super.dispose();
  }

  WordEntry get w => widget.entry;

  Future<void> _share() async {
    final boundary = _boundary.currentContext!.findRenderObject()
        as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile.fromData(bytes, mimeType: 'image/png', name: '${w.id}.png')
      ],
      text: '${w.w} — ${w.firstMeaning} #Dilge',
    ));
  }

  Future<void> _toggleListen() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    final ok = await _speech.initialize();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Konuşma tanıma bu cihazda desteklenmiyor')));
      }
      return;
    }
    setState(() {
      _listening = true;
      _heard = '';
      _spokenOk = null;
    });
    _speech.listen(
      listenOptions: SpeechListenOptions(
          localeId: 'en_US', listenFor: const Duration(seconds: 5)),
      onResult: (r) {
        setState(() => _heard = r.recognizedWords);
        if (r.finalResult) {
          _listening = false;
          _spokenOk = _matches(r.recognizedWords);
        }
      },
    );
  }

  bool _matches(String heard) {
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z\s]'), '').trim();
    final target = norm(w.w);
    return norm(heard)
        .split(RegExp(r'\s+'))
        .any((tok) => tok == target || target.startsWith(tok) && tok.length > 2);
  }

  @override
  Widget build(BuildContext context) {
    final tts = ref.read(ttsProvider);
    final progress = ref.watch(progressProvider);
    final ds = ref.watch(datasetReadyProvider).value!;
    final stage = progress.srs[w.id]?.stage ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(w.w), actions: [
        IconButton(icon: Icon(Icons.share), onPressed: _share),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        // shareable card
        RepaintBoundary(
          key: _boundary,
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(w.imagePath,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Icon(Icons.image, size: 120)),
              ),
              const SizedBox(height: 10),
              Text(w.w,
                  style: TextStyle(
                      fontSize: 26, fontWeight: FontWeight.w800)),
              Text(w.firstMeaning,
                  style: TextStyle(
                      fontSize: 16, color: AppTheme.textMuted)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(w.w,
                        style: TextStyle(
                            fontSize: 30, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 8),
                    if (_stageIcons[stage] != null)
                      Chip(
                        avatar: Icon(_stageIcons[stage],
                            size: 16, color: _stageColors[stage]),
                        label: Text(_stageLabels[stage],
                            style: TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                      ),
                  ]),
                  Text('${w.uk}  •  ${w.cefr}  •  ${w.topic}',
                      style: TextStyle(color: AppTheme.textMuted)),
                ]),
          ),
          IconButton.filled(
            icon: Icon(Icons.volume_up),
            onPressed: () => tts.speakWord(w),
          ),
        ]),
        // speaking practice
        Card(
          child: ListTile(
            leading: Icon(
                _listening ? Icons.mic : Icons.mic_none,
                color: _listening ? AppTheme.red : AppTheme.blue),
            title: Text(_listening
                ? 'Dinleniyor... "${w.w}" de'
                : 'Telaffuz dene: "${w.w}"'),
            subtitle: _heard.isNotEmpty
                ? Text(
                    'Duyulan: $_heard${_spokenOk == true ? '  ✓' : _spokenOk == false ? '  ✗' : ''}',
                    style: TextStyle(
                        color: _spokenOk == true
                            ? AppTheme.green
                            : _spokenOk == false
                                ? AppTheme.red
                                : AppTheme.textMuted))
                : Text('Mikrofona dokun ve kelimeyi söyle'),
            onTap: _toggleListen,
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 8),
            child: TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                icon: Icon(Icons.edit_note),
                hintText: 'Kendi notun (örn. nasıl hatırlıyorsun?)',
                border: InputBorder.none,
              ),
              onChanged: (v) =>
                  ref.read(progressProvider).setNote(w.id, v),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _section('Anlamlar', [
          Card(
            child: Column(children: [
              for (var i = 0; i < w.senses.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  dense: true,
                  leading: Chip(
                      label: Text(w.senses[i].pos),
                      visualDensity: VisualDensity.compact),
                  title: Text(w.senses[i].zh,
                      style:
                          TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(w.senses[i].en),
                  trailing: IconButton(
                      icon: Icon(Icons.volume_up,
                          size: 20, color: AppTheme.green),
                      tooltip: 'Türkçe dinle',
                      onPressed: () =>
                          tts.speakTr(w.senses[i].zh)),
                ),
              ],
            ]),
          ),
        ]),
        _section('Örnek Cümleler', [
          Card(
            child: Column(children: [
              for (var i = 0; i < w.ex.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  dense: true,
                  title: Text(w.ex[i].en),
                  subtitle: Text(w.ex[i].zh),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        icon: Icon(Icons.volume_up,
                            size: 20, color: AppTheme.blue),
                        tooltip: 'İngilizce dinle',
                        onPressed: () => tts.speakExample(w, i)),
                    IconButton(
                        icon: Icon(Icons.volume_up,
                            size: 20, color: AppTheme.green),
                        tooltip: 'Türkçe dinle',
                        onPressed: () =>
                            tts.speakTr(w.ex[i].zh)),
                  ]),
                ),
              ],
            ]),
          ),
        ]),
        _section('Eşdizimler', [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in w.col)
              ActionChip(
                  label: Text(c.replaceAll('｜', ' = ')),
                  onPressed: () => tts.speak(c.split('｜').first)),
          ]),
        ]),
        if (w.fam.isNotEmpty)
          _section('Kelime Ailesi', [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final f in w.fam) _famChip(f, ds),
            ]),
          ]),
        if (w.syn.isNotEmpty || w.ant.isNotEmpty)
          _section('Eş / Zıt Anlamlı', [
            if (w.syn.isNotEmpty)
              Text('Eş: ${w.syn.join(', ')}',
                  style: TextStyle(fontWeight: FontWeight.w500)),
            if (w.ant.isNotEmpty)
              Text('Zıt: ${w.ant.join(', ')}',
                  style: TextStyle(fontWeight: FontWeight.w500)),
          ]),
        if (w.tip.isNotEmpty)
          _section('İpucu', [
            Card(
              color: AppTheme.gold.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Icon(Icons.lightbulb_outline, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(w.tip)),
                ]),
              ),
            ),
          ]),
        const SizedBox(height: 40),
      ]),
    );
  }

  /// Family member chip — opens its detail if it exists in the dataset.
  Widget _famChip(String fam, ds) {
    final bare = fam.replaceAll(RegExp(r'\s*\(.*\)'), '').trim();
    return ActionChip(
      label: Text(fam),
      onPressed: () async {
        final e = await ds.entryById(bare.toLowerCase());
        if (e != null && mounted) {
          Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => WordDetailScreen(entry: e)));
        } else {
          ref.read(ttsProvider).speak(bare);
        }
      },
    );
  }

  Widget _section(String title, List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(title,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          ...children,
        ],
      );
}
