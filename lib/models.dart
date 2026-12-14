// Data models matching the Bilge dataset schema.

class Sense {
  final String pos; // n., v., adj. ...
  final String zh;  // Turkish meaning
  final String en;  // English definition
  const Sense({required this.pos, required this.zh, required this.en});

  factory Sense.fromJson(Map<String, dynamic> j) =>
      Sense(pos: j['pos'] ?? '', zh: j['zh'] ?? '', en: j['en'] ?? '');
}

class Example {
  final String en;
  final String zh;
  const Example({required this.en, required this.zh});

  factory Example.fromJson(Map<String, dynamic> j) =>
      Example(en: j['en'] ?? '', zh: j['zh'] ?? '');
}

/// Full word card from entries/{chunk}.json
class WordEntry {
  final String id;
  final String w; // display word
  final String uk;
  final String us;
  final List<Sense> senses;
  final List<Example> ex;
  final List<String> col; // "en｜tr" pairs
  final List<String> fam;
  final List<String> syn;
  final List<String> ant;
  final String tip;
  final String cefr;
  final String topic;
  final int m; // media bitmask

  const WordEntry({
    required this.id,
    required this.w,
    required this.uk,
    required this.us,
    required this.senses,
    required this.ex,
    required this.col,
    required this.fam,
    required this.syn,
    required this.ant,
    required this.tip,
    required this.cefr,
    required this.topic,
    required this.m,
  });

  factory WordEntry.fromJson(Map<String, dynamic> j) => WordEntry(
        id: j['id'] ?? '',
        w: j['w'] ?? '',
        uk: j['uk'] ?? '',
        us: j['us'] ?? '',
        senses:
            (j['senses'] as List? ?? []).map((e) => Sense.fromJson(e)).toList(),
        ex: (j['ex'] as List? ?? []).map((e) => Example.fromJson(e)).toList(),
        col: (j['col'] as List? ?? []).cast<String>(),
        fam: (j['fam'] as List? ?? []).cast<String>(),
        syn: (j['syn'] as List? ?? []).cast<String>(),
        ant: (j['ant'] as List? ?? []).cast<String>(),
        tip: j['tip'] ?? '',
        cefr: j['cefr'] ?? 'A1',
        topic: j['topic'] ?? 'daily',
        m: j['m'] ?? 15,
      );

  String get firstMeaning => senses.isEmpty ? '' : senses.first.zh;
  String get allMeanings =>
      senses.map((s) => '${s.pos} ${s.zh}').join('; ');
  String get imagePath => 'assets/img/$id.webp';
  String get firstExample => ex.isEmpty ? '' : ex.first.en;
}

/// Compact index row from index.json `words` array.
class WordSummary {
  final String id;
  final String word;
  final String zh;
  final String ipa;
  final int cefrIndex;
  final int topicIndex;
  final int media;
  final String more;

  const WordSummary({
    required this.id,
    required this.word,
    required this.zh,
    required this.ipa,
    required this.cefrIndex,
    required this.topicIndex,
    required this.media,
    required this.more,
  });

  factory WordSummary.fromList(List<dynamic> a) => WordSummary(
        id: a[0],
        word: a[1],
        zh: a[2],
        ipa: a[3],
        cefrIndex: a[4],
        topicIndex: a[5],
        media: a[6],
        more: a[7] ?? '',
      );
}
