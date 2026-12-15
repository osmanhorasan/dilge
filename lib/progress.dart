import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Per-word SRS record (SM-2 lite).
class SrsRecord {
  int correct;
  int wrong;
  double ease;
  int intervalDays;
  int dueMs;
  SrsRecord({
    this.correct = 0,
    this.wrong = 0,
    this.ease = 2.5,
    this.intervalDays = 0,
    this.dueMs = 0,
  });

  bool get isDue => dueMs > 0 && DateTime.now().millisecondsSinceEpoch >= dueMs;
  bool get seen => correct > 0 || wrong > 0;

  /// Mastery stage 0..3: tohum -> filiz -> büyüyen -> çiçek (mastered)
  int get stage => intervalDays >= 10
      ? 3
      : intervalDays >= 3
          ? 2
          : seen
              ? 1
              : 0;

  void grade(bool ok) {
    if (ok) {
      correct++;
      ease = (ease + 0.1).clamp(1.3, 3.0);
      // smooth schedule: 1d -> 3d -> 7d -> 16d -> 35d -> ease-scaled
      intervalDays = switch (intervalDays) {
        0 => 1,
        1 => 3,
        3 => 7,
        7 => 16,
        _ => (intervalDays * ease).round(),
      };
      dueMs = DateTime.now()
          .add(Duration(days: intervalDays))
          .millisecondsSinceEpoch;
    } else {
      wrong++;
      ease = (ease - 0.2).clamp(1.3, 3.0);
      intervalDays = 0;
      // lapse: relearn soon, same session-ish
      dueMs = DateTime.now()
          .add(const Duration(minutes: 10))
          .millisecondsSinceEpoch;
    }
  }

  Map<String, dynamic> toJson() =>
      {'c': correct, 'w': wrong, 'e': ease, 'i': intervalDays, 'd': dueMs};

  factory SrsRecord.fromJson(Map<String, dynamic> j) => SrsRecord(
        correct: j['c'] ?? 0,
        wrong: j['w'] ?? 0,
        ease: (j['e'] ?? 2.5).toDouble(),
        intervalDays: j['i'] ?? 0,
        dueMs: j['d'] ?? 0,
      );
}

class LevelState {
  bool completed;
  int stars;
  int bestXp;
  LevelState({this.completed = false, this.stars = 0, this.bestXp = 0});

  Map<String, dynamic> toJson() => {'c': completed, 's': stars, 'x': bestXp};
  factory LevelState.fromJson(Map<String, dynamic> j) => LevelState(
      completed: j['c'] ?? false, stars: j['s'] ?? 0, bestXp: j['x'] ?? 0);
}

class Quest {
  final String id;
  final String title;
  final int target;
  final int reward; // gems
  int progress;
  bool claimed;
  Quest(this.id, this.title, this.target, this.reward,
      {this.progress = 0, this.claimed = false});

  bool get done => progress >= target;

  Map<String, dynamic> toJson() =>
      {'i': id, 't': title, 'g': target, 'r': reward, 'p': progress, 'c': claimed};
  factory Quest.fromJson(Map<String, dynamic> j) =>
      Quest(j['i'], j['t'], j['g'], j['r'], progress: j['p'] ?? 0, claimed: j['c'] ?? false);
}

class Achievement {
  final String id;
  final String title;
  final String desc;
  const Achievement(this.id, this.title, this.desc);
}

/// Persistent user progress: levels, per-word SRS, economy, quests, stats.
class ProgressStore extends ChangeNotifier {
  static const _kLevels = 'levels';
  static const _kSrs = 'srs';
  static const _kXp = 'xp';
  static const _kStreak = 'streak';
  static const _kLastDay = 'lastDay';
  static const _kDailyXp = 'dailyXp';
  static const _kDailyXpDay = 'dailyXpDay';
  static const _kXpHistory = 'xpHistory';
  static const _kGems = 'gems';
  static const _kFreezes = 'freezes';
  static const _kXpBoost = 'xpBoost';
  static const _kQuests = 'quests';
  static const _kQuestsDay = 'questsDay';
  static const _kPlacement = 'placementDone';
  static const _kNotifOn = 'notifOn';
  static const _kWordNotif = 'wordNotif';
  static const _kFavs = 'favs';
  static const _kSfxOn = 'sfxOn';
  static const _kAmbience = 'ambience';
  static const _kThemeId = 'themeId';
  static const _kThemesOwned = 'themesOwned';
  static const _kLightMode = 'lightMode';
  static const _kOnboarded = 'onboarded';
  static const _kOverlayOn = 'overlayOn';
  static const _kChallDay = 'challDay';
  static const _kChallBest = 'challBest';
  static const _kTimeBest = 'timeBest';
  static const _kGoal = 'dailyGoalV';
  static const _kNotes = 'notes';
  static const _kFontScale = 'fontScale';
  static const _kFriends = 'friends';
  static const _kVoiceId = 'voiceId';
  static const _kVoiceGender = 'voiceGender';
  static const _kVoiceAge = 'voiceAge';
  static const _kOnlineVoice = 'onlineVoice';

  late SharedPreferences _p;

  final Map<int, LevelState> levels = {};
  final Map<String, SrsRecord> srs = {};
  final Map<String, int> xpHistory = {};
  List<Quest> quests = [];
  String questsDay = '';
  int xp = 0;
  int streak = 0;
  int dailyXp = 0;
  int gems = 0;
  int streakFreezes = 1; // start with one freebie
  bool xpBoostNext = false;
  bool placementDone = false;
  bool notifOn = false;
  bool wordNotif = false;
  bool sfxOn = true;
  String ambience = ''; // '' = kapalı
  int themeId = 0;
  final Set<int> themesOwned = {0};
  bool lightMode = false;
  bool onboarded = false;
  bool overlayOn = false;
  int voiceId = 0; // eski kokoro seçici (migrasyon için okunur)
  String voiceGender = 'f'; // 'f' | 'm'
  String voiceAge = 'adult'; // 'child' | 'young' | 'adult' | 'elder'
  bool onlineVoice = true; // Edge-TTS HQ motor (internet gerekir)
  String challengeDay = '';
  int challengeBest = 0;
  int timeAttackBest = 0;
  final Set<String> favorites = {};
  final Map<String, String> notes = {};
  final List<String> friends = []; // "name|weeklyXp" paylaşım kodları
  double fontScale = 1.0;
  String lastDay = '';
  String dailyXpDay = '';

  int dailyGoal = 50;
  static const int freezePrice = 50;
  static const int xpBoostPrice = 30;

  void setDailyGoal(int v) {
    dailyGoal = v;
    _p.setInt(_kGoal, v);
    notifyListeners();
  }

  void setNote(String id, String text) {
    if (text.trim().isEmpty) {
      notes.remove(id);
    } else {
      notes[id] = text.trim();
    }
    _p.setString(_kNotes, jsonEncode(notes));
    notifyListeners();
  }

  void setVoiceId(int v) {
    voiceId = v;
    _p.setInt(_kVoiceId, v);
    notifyListeners();
  }

  void setVoice({String? gender, String? age}) {
    if (gender != null) voiceGender = gender;
    if (age != null) voiceAge = age;
    _p.setString(_kVoiceGender, voiceGender);
    _p.setString(_kVoiceAge, voiceAge);
    notifyListeners();
  }

  void setOnlineVoice(bool v) {
    onlineVoice = v;
    _p.setBool(_kOnlineVoice, v);
    notifyListeners();
  }

  void setFontScale(double v) {
    fontScale = v;
    _p.setDouble(_kFontScale, v);
    notifyListeners();
  }

  void persistFavorites() {
    _p.setStringList(_kFavs, favorites.toList());
    notifyListeners();
  }

  void addFriend(String name, int weeklyXp) {
    friends.removeWhere((f) => f.split('|').first == name);
    friends.add('$name|$weeklyXp');
    _p.setStringList(_kFriends, friends);
    notifyListeners();
  }

  void removeFriend(String name) {
    friends.removeWhere((f) => f.split('|').first == name);
    _p.setStringList(_kFriends, friends);
    notifyListeners();
  }

  /// Notification-action grading: runs in a background isolate where
  /// no ProgressStore exists — updates the 'srs' pref directly.
  static Future<void> applyBackgroundGrade(String id, bool ok) async {
    final p = await SharedPreferences.getInstance();
    final sr = p.getString(_kSrs);
    final map = sr == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(sr) as Map);
    final rec = map.containsKey(id)
        ? SrsRecord.fromJson(Map<String, dynamic>.from(map[id] as Map))
        : SrsRecord();
    rec.grade(ok);
    map[id] = rec.toJson();
    await p.setString(_kSrs, jsonEncode(map));
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    xp = _p.getInt(_kXp) ?? 0;
    streak = _p.getInt(_kStreak) ?? 0;
    lastDay = _p.getString(_kLastDay) ?? '';
    dailyXp = _p.getInt(_kDailyXp) ?? 0;
    dailyXpDay = _p.getString(_kDailyXpDay) ?? '';
    gems = _p.getInt(_kGems) ?? 0;
    streakFreezes = _p.getInt(_kFreezes) ?? 1;
    xpBoostNext = _p.getBool(_kXpBoost) ?? false;
    placementDone = _p.getBool(_kPlacement) ?? false;
    notifOn = _p.getBool(_kNotifOn) ?? false;
    wordNotif = _p.getBool(_kWordNotif) ?? false;
    favorites.addAll(_p.getStringList(_kFavs) ?? const []);
    sfxOn = _p.getBool(_kSfxOn) ?? true;
    ambience = _p.getString(_kAmbience) ?? '';
    themeId = _p.getInt(_kThemeId) ?? 0;
    themesOwned.addAll(
        (_p.getStringList(_kThemesOwned) ?? const []).map(int.parse));
    lightMode = _p.getBool(_kLightMode) ?? false;
    onboarded = _p.getBool(_kOnboarded) ?? false;
    overlayOn = _p.getBool(_kOverlayOn) ?? false;
    challengeDay = _p.getString(_kChallDay) ?? '';
    challengeBest = _p.getInt(_kChallBest) ?? 0;
    timeAttackBest = _p.getInt(_kTimeBest) ?? 0;
    dailyGoal = _p.getInt(_kGoal) ?? 50;
    questsDay = _p.getString(_kQuestsDay) ?? '';
    fontScale = _p.getDouble(_kFontScale) ?? 1.0;
    voiceId = _p.getInt(_kVoiceId) ?? 0;
    voiceGender = _p.getString(_kVoiceGender) ??
        (voiceId >= 5 ? 'm' : 'f');
    voiceAge = _p.getString(_kVoiceAge) ??
        (const [1, 4].contains(voiceId) ? 'young' : 'adult');
    onlineVoice = _p.getBool(_kOnlineVoice) ?? true;
    friends.addAll(_p.getStringList(_kFriends) ?? const []);
    final nt = _p.getString(_kNotes);
    if (nt != null) {
      (jsonDecode(nt) as Map<String, dynamic>)
          .forEach((k, v) => notes[k] = '$v');
    }

    final hist = _p.getString(_kXpHistory);
    if (hist != null) {
      (jsonDecode(hist) as Map<String, dynamic>)
          .forEach((k, v) => xpHistory[k] = (v as num).toInt());
    }
    final lv = _p.getString(_kLevels);
    if (lv != null) {
      (jsonDecode(lv) as Map<String, dynamic>).forEach((k, v) =>
          levels[int.parse(k)] = LevelState.fromJson(v));
    }
    final sr = _p.getString(_kSrs);
    if (sr != null) {
      (jsonDecode(sr) as Map<String, dynamic>)
          .forEach((k, v) => srs[k] = SrsRecord.fromJson(v));
    }
    final qs = _p.getString(_kQuests);
    if (qs != null) {
      quests = (jsonDecode(qs) as List).map((e) => Quest.fromJson(e)).toList();
    }
    _rollDay();
  }

  String _today() => DateTime.now().toIso8601String().substring(0, 10);

  void _rollDay() {
    final today = _today();
    if (dailyXpDay != today) {
      dailyXp = 0;
      dailyXpDay = today;
    }
    if (questsDay != today) {
      questsDay = today;
      quests = _genQuests();
      _saveQuests();
    }
  }

  List<Quest> _genQuests() {
    final rng = Random(_today().hashCode);
    const pool = [
      ('correct', '10 doğru cevap', 10, 10),
      ('correct25', '25 doğru cevap', 25, 25),
      ('lesson', '1 ders tamamla', 1, 20),
      ('lesson3', '3 ders tamamla', 3, 40),
      ('xp30', '30 puan kazan', 30, 15),
      ('review', '5 kelime tekrar et', 5, 20),
      ('perfect', 'Hatasız ders bitir', 1, 30),
    ];
    final shuffled = List.of(pool)..shuffle(rng);
    return shuffled
        .take(3)
        .map((e) => Quest(e.$1, e.$2, e.$3, e.$4))
        .toList();
  }

  bool isLevelUnlocked(int index) =>
      index == 0 || (levels[index - 1]?.completed ?? false);

  int get dueCount => srs.values.where((r) => r.isDue).length;
  int get learnedCount => srs.values.where((r) => r.seen).length;
  int get masteredCount => srs.values.where((r) => r.stage == 3).length;
  int get completedLevels => levels.values.where((l) => l.completed).length;

  SrsRecord recordFor(String id) => srs.putIfAbsent(id, SrsRecord.new);

  void gradeWord(String id, bool ok) {
    recordFor(id).grade(ok);
    _saveSrs();
    if (ok) bumpQuest('correct');
  }

  void addXp(int amount) {
    _rollDay();
    xp += amount;
    dailyXp += amount;
    _p.setInt(_kXp, xp);
    _p.setInt(_kDailyXp, dailyXp);
    _p.setString(_kDailyXpDay, dailyXpDay);
    xpHistory[dailyXpDay] = dailyXp;
    _p.setString(_kXpHistory, jsonEncode(xpHistory));
    bumpQuest('xp30', amount);
    notifyListeners();
  }

  void addGems(int amount) {
    gems += amount;
    _p.setInt(_kGems, gems);
    notifyListeners();
  }

  /// Quest progress. [amount] added to matching quest counters.
  void bumpQuest(String type, [int amount = 1]) {
    for (final q in quests) {
      if (q.id == type ||
          (type == 'lesson' && q.id.startsWith('lesson')) ||
          (type == 'correct' && q.id.startsWith('correct')) ||
          (type == 'xp30' && q.id == 'xp30')) {
        q.progress = min(q.target, q.progress + amount);
      }
    }
    _saveQuests();
  }

  int claimQuest(String id) {
    final q = quests.firstWhere((q) => q.id == id,
        orElse: () => Quest(id, '', 1, 0, claimed: true));
    if (q.done && !q.claimed) {
      q.claimed = true;
      addGems(q.reward);
      _saveQuests();
      return q.reward;
    }
    return 0;
  }

  void _saveQuests() {
    _p.setString(_kQuestsDay, questsDay);
    _p.setString(_kQuests, jsonEncode(quests.map((q) => q.toJson()).toList()));
    notifyListeners();
  }

  bool buyStreakFreeze() {
    if (gems < freezePrice) return false;
    gems -= freezePrice;
    streakFreezes++;
    _p.setInt(_kGems, gems);
    _p.setInt(_kFreezes, streakFreezes);
    notifyListeners();
    return true;
  }

  bool buyXpBoost() {
    if (gems < xpBoostPrice) return false;
    gems -= xpBoostPrice;
    xpBoostNext = true;
    _p.setInt(_kGems, gems);
    _p.setBool(_kXpBoost, true);
    notifyListeners();
    return true;
  }

  /// Multiplies xp if a boost was bought; consumes it.
  int applyBoost(int base) {
    if (!xpBoostNext) return base;
    xpBoostNext = false;
    _p.setBool(_kXpBoost, false);
    return base * 2;
  }

  /// Called on lesson completion — updates level state + streak (+freeze).
  void completeLevel(int levelIndex, int stars, int gainedXp,
      {bool perfect = false}) {
    if (levelIndex >= 0) {
      final st = levels.putIfAbsent(levelIndex, LevelState.new);
      st.completed = true;
      if (stars > st.stars) st.stars = stars;
      if (gainedXp > st.bestXp) st.bestXp = gainedXp;
      _p.setString(_kLevels,
          jsonEncode(levels.map((k, v) => MapEntry(k.toString(), v.toJson()))));
    }

    final today = _today();
    if (lastDay != today) {
      final yesterday = DateTime.now()
          .subtract(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);
      if (lastDay == yesterday) {
        streak++;
      } else if (streakFreezes > 0 && lastDay.isNotEmpty) {
        streakFreezes--; // streak korundu
        _p.setInt(_kFreezes, streakFreezes);
        streak++;
      } else {
        streak = 1;
      }
      lastDay = today;
      _p.setInt(_kStreak, streak);
      _p.setString(_kLastDay, lastDay);
    }
    bumpQuest('lesson');
    if (perfect) bumpQuest('perfect');
    addGems(5);
    notifyListeners();
  }

  void markReviewDone(int count) => bumpQuest('review', count);

  /// Placement: mark levels 0..n-1 complete and seed known words.
  void applyPlacement(int unlockedThroughLevel, List<String> knownWordIds) {
    for (var i = 0; i <= unlockedThroughLevel; i++) {
      final st = levels.putIfAbsent(i, LevelState.new);
      st.completed = true;
      if (st.stars == 0) st.stars = 1;
    }
    for (final id in knownWordIds) {
      final r = recordFor(id);
      if (!r.seen) {
        r.correct = 2;
        r.intervalDays = 30;
        r.dueMs = DateTime.now()
            .add(const Duration(days: 30))
            .millisecondsSinceEpoch;
      }
    }
    placementDone = true;
    _p.setBool(_kPlacement, true);
    _p.setString(_kLevels,
        jsonEncode(levels.map((k, v) => MapEntry(k.toString(), v.toJson()))));
    _saveSrs();
  }

  void setNotif(bool v) {
    notifOn = v;
    _p.setBool(_kNotifOn, v);
    notifyListeners();
  }

  void toggleFavorite(String id) {
    if (!favorites.remove(id)) favorites.add(id);
    _p.setStringList(_kFavs, favorites.toList());
    notifyListeners();
  }

  void setWordNotif(bool v) {
    wordNotif = v;
    _p.setBool(_kWordNotif, v);
    notifyListeners();
  }

  void setSfx(bool v) {
    sfxOn = v;
    _p.setBool(_kSfxOn, v);
    notifyListeners();
  }

  void setAmbience(String key) {
    ambience = key;
    _p.setString(_kAmbience, key);
    notifyListeners();
  }

  void setTheme(int id) {
    themeId = id;
    _p.setInt(_kThemeId, id);
    notifyListeners();
  }

  static const themePrices = {1: 100, 2: 150, 3: 200};

  bool buyTheme(int id) {
    final price = themePrices[id] ?? 0;
    if (themesOwned.contains(id) || gems < price) return false;
    gems -= price;
    themesOwned.add(id);
    _p.setInt(_kGems, gems);
    _p.setStringList(
        _kThemesOwned, themesOwned.map((e) => '$e').toList());
    notifyListeners();
    return true;
  }

  void setLightMode(bool v) {
    lightMode = v;
    _p.setBool(_kLightMode, v);
    notifyListeners();
  }

  void setOnboarded() {
    onboarded = true;
    _p.setBool(_kOnboarded, true);
    notifyListeners();
  }

  void setOverlayOn(bool v) {
    overlayOn = v;
    _p.setBool(_kOverlayOn, v);
    notifyListeners();
  }

  /// Daily challenge: same 10-question quiz per calendar day.
  bool get challengeDoneToday => challengeDay == _today();

  void saveChallengeScore(int score) {
    challengeDay = _today();
    if (score > challengeBest) challengeBest = score;
    _p.setString(_kChallDay, challengeDay);
    _p.setInt(_kChallBest, challengeBest);
    notifyListeners();
  }

  void saveTimeAttackScore(int score) {
    if (score > timeAttackBest) {
      timeAttackBest = score;
      _p.setInt(_kTimeBest, score);
      notifyListeners();
    }
  }

  /// Words the user got wrong (error journal), most-missed first.
  List<String> mistakeIds() => (srs.entries
          .where((e) => e.value.wrong > 0)
          .toList()
        ..sort((a, b) => b.value.wrong.compareTo(a.value.wrong)))
      .map((e) => e.key)
      .toList();

  /// Full progress backup as JSON (export/import without account).
  Map<String, dynamic> toJson() => {
        'levels': levels.map((k, v) => MapEntry('$k', v.toJson())),
        'srs': srs.map((k, v) => MapEntry(k, v.toJson())),
        'xpHistory': xpHistory,
        'xp': xp,
        'streak': streak,
        'lastDay': lastDay,
        'dailyXp': dailyXp,
        'dailyXpDay': dailyXpDay,
        'gems': gems,
        'freezes': streakFreezes,
        'placementDone': placementDone,
        'favs': favorites.toList(),
        'notes': notes,
        'friends': friends,
        'challBest': challengeBest,
        'timeBest': timeAttackBest,
        'onboarded': onboarded,
      };

  void importJson(Map<String, dynamic> j) {
    levels.clear();
    (j['levels'] as Map? ?? {}).forEach((k, v) =>
        levels[int.parse('$k')] = LevelState.fromJson(
            Map<String, dynamic>.from(v as Map)));
    srs.clear();
    (j['srs'] as Map? ?? {}).forEach((k, v) => srs['$k'] =
        SrsRecord.fromJson(Map<String, dynamic>.from(v as Map)));
    xpHistory.clear();
    (j['xpHistory'] as Map? ?? {})
        .forEach((k, v) => xpHistory['$k'] = (v as num).toInt());
    xp = j['xp'] ?? 0;
    streak = j['streak'] ?? 0;
    lastDay = j['lastDay'] ?? '';
    dailyXp = j['dailyXp'] ?? 0;
    dailyXpDay = j['dailyXpDay'] ?? '';
    gems = j['gems'] ?? 0;
    streakFreezes = j['freezes'] ?? 1;
    placementDone = j['placementDone'] ?? false;
    favorites
      ..clear()
      ..addAll((j['favs'] as List? ?? []).cast<String>());
    notes
      ..clear()
      ..addAll((j['notes'] as Map? ?? {})
          .map((k, v) => MapEntry('$k', '$v')));
    friends
      ..clear()
      ..addAll((j['friends'] as List? ?? []).cast<String>());
    challengeBest = j['challBest'] ?? 0;
    timeAttackBest = j['timeBest'] ?? 0;
    onboarded = j['onboarded'] ?? false;
    _persistAll();
  }

  void _persistAll() {
    _p.setInt(_kXp, xp);
    _p.setInt(_kStreak, streak);
    _p.setString(_kLastDay, lastDay);
    _p.setInt(_kDailyXp, dailyXp);
    _p.setString(_kDailyXpDay, dailyXpDay);
    _p.setInt(_kGems, gems);
    _p.setInt(_kFreezes, streakFreezes);
    _p.setBool(_kPlacement, placementDone);
    _p.setInt(_kChallBest, challengeBest);
    _p.setInt(_kTimeBest, timeAttackBest);
    _p.setBool(_kOnboarded, onboarded);
    _p.setStringList(_kFavs, favorites.toList());
    _p.setString(_kNotes, jsonEncode(notes));
    _p.setStringList(_kFriends, friends);
    _p.setString(_kXpHistory, jsonEncode(xpHistory));
    _p.setString(_kLevels,
        jsonEncode(levels.map((k, v) => MapEntry(k.toString(), v.toJson()))));
    _saveSrs();
  }

  List<(String, int)> xpSeries({int days = 7}) {
    final out = <(String, int)>[];
    for (var i = days - 1; i >= 0; i--) {
      final d = DateTime.now().subtract(Duration(days: i));
      final key = d.toIso8601String().substring(0, 10);
      out.add((key.substring(5), xpHistory[key] ?? 0));
    }
    return out;
  }

  /// XP earned this ISO week (Mon..today).
  int get weekXp {
    final now = DateTime.now();
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      final d = now.subtract(Duration(days: i));
      if (d.weekday > now.weekday) break;
      sum += xpHistory[d.toIso8601String().substring(0, 10)] ?? 0;
    }
    return sum;
  }

  /// Fake league: deterministic bots for this ISO week.
  List<(String, int, bool)> league() {
    const names = [
      'Ayşe', 'Mehmet', 'Zeynep', 'Can', 'Elif', 'Burak', 'Selin',
      'Emre', 'Deniz', 'Mert', 'İrem', 'Kaan', 'Ece', 'Onur',
    ];
    final weekSeed =
        '${DateTime.now().year}-W${_isoWeek()}'.hashCode;
    final rng = Random(weekSeed);
    final dayFrac = (DateTime.now().weekday - 1) / 6.0; // week progress
    final rows = <(String, int, bool)>[];
    for (final n in names) {
      final base = 60 + rng.nextInt(500);
      final weekly = (base * (0.35 + dayFrac)).round() + rng.nextInt(80);
      rows.add((n, weekly, false));
    }
    rows.add(('Sen', weekXp, true));
    for (final f in friends) {
      final parts = f.split('|');
      final fxp = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
      rows.add(('${parts.first} 🤝', fxp, false));
    }
    rows.sort((a, b) => b.$2.compareTo(a.$2));
    return rows;
  }

  int _isoWeek() {
    final d = DateTime.now();
    final thursday = d.add(Duration(days: 3 - (d.weekday - 1)));
    final firstThursday =
        DateTime(thursday.year).add(Duration(days: 3 - (DateTime(thursday.year).weekday - 1)));
    return ((thursday.difference(firstThursday).inDays) / 7).floor() + 1;
  }

  List<(Achievement, bool)> achievements() {
    bool done(int n) => completedLevels >= n;
    return [
      (const Achievement('first', 'İlk Adım', 'İlk seviyeni tamamla'), done(1)),
      (const Achievement('ten', 'Yolcu', '10 seviye tamamla'), done(10)),
      (const Achievement('half', 'Kaşif', 'Tüm seviyelerin yarısını bitir'),
          completedLevels >= 36),
      (const Achievement('streak7', 'Alev', '7 gün seri'), streak >= 7),
      (const Achievement('streak30', 'Volkan', '30 gün seri'), streak >= 30),
      (const Achievement('learn100', 'Sözlükçü', '100 kelime öğren'),
          learnedCount >= 100),
      (const Achievement('learn500', 'Kütüphaneci', '500 kelime öğren'),
          learnedCount >= 500),
      (const Achievement('master50', 'Bahçıvan', '50 kelimeyi ustalaştır'),
          masteredCount >= 50),
      (const Achievement('xp1000', 'Şampiyon', '1000 toplam puan'), xp >= 1000),
      (const Achievement('rich', 'Koleksiyoncu', '500 elmas biriktir'),
          gems >= 500),
    ];
  }

  void _saveSrs() {
    _p.setString(_kSrs, jsonEncode(srs.map((k, v) => MapEntry(k, v.toJson()))));
    notifyListeners();
  }
}
