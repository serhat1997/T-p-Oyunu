import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'l10n.dart';
import 'theme.dart';

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class DailyReward {
  final int coins;
  final int hints;
  final int undos;
  const DailyReward(this.coins, this.hints, this.undos);
}

/// 7 günlük giriş ödülü döngüsü (7. gün büyük sandık).
const List<DailyReward> kDailyRewards = [
  DailyReward(50, 0, 0),
  DailyReward(0, 2, 0),
  DailyReward(100, 0, 0),
  DailyReward(0, 0, 3),
  DailyReward(150, 0, 0),
  DailyReward(60, 1, 2),
  DailyReward(300, 3, 3),
];

enum QuestType { win, stars, pours, daily, spin }

class Achievement {
  final String id;
  final String titleKey;
  final int target;
  final int reward;
  final int Function(AppState) progress;
  const Achievement(this.id, this.titleKey, this.target, this.reward, this.progress);
}

class AppState extends ChangeNotifier {
  AppState._(this._p);

  final SharedPreferences _p;

  // ---- ekonomi ----
  int coins = 100;
  int hints = 2;
  int undos = 3;

  // ---- ilerleme ----
  int level = 1; // oynanacak sıradaki seviye
  List<int> stars = <int>[];
  int totalWins = 0;
  int totalPours = 0;
  int bestStreak = 0;
  int dailyChallengeWins = 0;
  String dailyChallengeDate = '';

  // ---- günlük ödül ----
  String lastClaimDate = '';
  int dailyStreak = 0;

  // ---- çark ----
  String lastSpinDate = '';
  String extraSpinDate = '';
  int extraSpinCount = 0;

  // ---- reklamla bedava coin ----
  String adCoinDate = '';
  int adCoinCount = 0;

  // ---- görevler ----
  String questDate = '';
  List<int> questTypes = <int>[];
  List<int> questTargets = <int>[];
  List<int> questProgress = <int>[];
  List<int> questClaimed = <int>[];
  bool questBonusClaimed = false;

  // ---- başarımlar ----
  Set<String> achClaimed = <String>{};

  // ---- ayarlar ----
  bool sfx = true;
  bool music = true;
  bool haptics = true;
  String lang = 'auto'; // auto | tr | en
  String themeId = 'neon';
  Set<String> ownedThemes = <String>{'neon'};
  bool adsRemoved = false;
  bool tutorialSeen = false;

  static Future<AppState> load() async {
    final p = await SharedPreferences.getInstance();
    final s = AppState._(p);
    s._read();
    s._ensureQuests();
    L10n.code = s.langCode;
    return s;
  }

  // ------------------------------------------------------------------
  // Okuma / yazma
  // ------------------------------------------------------------------
  void _read() {
    coins = _p.getInt('coins') ?? 100;
    hints = _p.getInt('hints') ?? 2;
    undos = _p.getInt('undos') ?? 3;
    level = _p.getInt('level') ?? 1;
    stars = _ints(_p.getString('stars'));
    totalWins = _p.getInt('totalWins') ?? 0;
    totalPours = _p.getInt('totalPours') ?? 0;
    bestStreak = _p.getInt('bestStreak') ?? 0;
    dailyChallengeWins = _p.getInt('dailyChallengeWins') ?? 0;
    dailyChallengeDate = _p.getString('dailyChallengeDate') ?? '';
    lastClaimDate = _p.getString('lastClaimDate') ?? '';
    dailyStreak = _p.getInt('dailyStreak') ?? 0;
    lastSpinDate = _p.getString('lastSpinDate') ?? '';
    extraSpinDate = _p.getString('extraSpinDate') ?? '';
    extraSpinCount = _p.getInt('extraSpinCount') ?? 0;
    adCoinDate = _p.getString('adCoinDate') ?? '';
    adCoinCount = _p.getInt('adCoinCount') ?? 0;
    questDate = _p.getString('questDate') ?? '';
    questTypes = _ints(_p.getString('questTypes'));
    questTargets = _ints(_p.getString('questTargets'));
    questProgress = _ints(_p.getString('questProgress'));
    questClaimed = _ints(_p.getString('questClaimed'));
    questBonusClaimed = _p.getBool('questBonusClaimed') ?? false;
    achClaimed = (_p.getStringList('achClaimed') ?? <String>[]).toSet();
    sfx = _p.getBool('sfx') ?? true;
    music = _p.getBool('music') ?? true;
    haptics = _p.getBool('haptics') ?? true;
    lang = _p.getString('lang') ?? 'auto';
    themeId = _p.getString('themeId') ?? 'neon';
    ownedThemes = (_p.getStringList('ownedThemes') ?? <String>['neon']).toSet();
    adsRemoved = _p.getBool('adsRemoved') ?? false;
    tutorialSeen = _p.getBool('tutorialSeen') ?? false;
  }

  static List<int> _ints(String? s) {
    if (s == null || s.isEmpty) return <int>[];
    return s.split(',').map((e) => int.tryParse(e) ?? 0).toList();
  }

  Future<void> flush() async {
    final p = _p;
    await p.setInt('coins', coins);
    await p.setInt('hints', hints);
    await p.setInt('undos', undos);
    await p.setInt('level', level);
    await p.setString('stars', stars.join(','));
    await p.setInt('totalWins', totalWins);
    await p.setInt('totalPours', totalPours);
    await p.setInt('bestStreak', bestStreak);
    await p.setInt('dailyChallengeWins', dailyChallengeWins);
    await p.setString('dailyChallengeDate', dailyChallengeDate);
    await p.setString('lastClaimDate', lastClaimDate);
    await p.setInt('dailyStreak', dailyStreak);
    await p.setString('lastSpinDate', lastSpinDate);
    await p.setString('extraSpinDate', extraSpinDate);
    await p.setInt('extraSpinCount', extraSpinCount);
    await p.setString('adCoinDate', adCoinDate);
    await p.setInt('adCoinCount', adCoinCount);
    await p.setString('questDate', questDate);
    await p.setString('questTypes', questTypes.join(','));
    await p.setString('questTargets', questTargets.join(','));
    await p.setString('questProgress', questProgress.join(','));
    await p.setString('questClaimed', questClaimed.join(','));
    await p.setBool('questBonusClaimed', questBonusClaimed);
    await p.setStringList('achClaimed', achClaimed.toList());
    await p.setBool('sfx', sfx);
    await p.setBool('music', music);
    await p.setBool('haptics', haptics);
    await p.setString('lang', lang);
    await p.setString('themeId', themeId);
    await p.setStringList('ownedThemes', ownedThemes.toList());
    await p.setBool('adsRemoved', adsRemoved);
    await p.setBool('tutorialSeen', tutorialSeen);
  }

  Timer? _saveTimer;

  void _changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 300), () {
      flush();
    });
  }

  // ------------------------------------------------------------------
  // Tarih yardımcıları
  // ------------------------------------------------------------------
  String get today => dateKey(DateTime.now());
  String get yesterday => dateKey(DateTime.now().subtract(const Duration(days: 1)));

  /// Gün değişmiş olabilir (uygulama arka plandan dönünce çağrılır).
  void refreshDay() {
    final before = questDate;
    _ensureQuests();
    if (before != questDate) _changed();
  }

  // ------------------------------------------------------------------
  // Ayarlar
  // ------------------------------------------------------------------
  GameTheme get theme => GameTheme.byId(themeId);

  String get langCode {
    if (lang == 'tr' || lang == 'en') return lang;
    final code = ui.PlatformDispatcher.instance.locale.languageCode;
    return code == 'tr' ? 'tr' : 'en';
  }

  void setSfx(bool v) {
    sfx = v;
    _changed();
  }

  void setMusic(bool v) {
    music = v;
    _changed();
  }

  void setHaptics(bool v) {
    haptics = v;
    _changed();
  }

  void setLang(String v) {
    lang = v;
    L10n.code = langCode;
    _changed();
  }

  void setTutorialSeen() {
    if (tutorialSeen) return;
    tutorialSeen = true;
    _changed();
  }

  void setAdsRemoved(bool v) {
    adsRemoved = v;
    _changed();
  }

  // ------------------------------------------------------------------
  // Ekonomi
  // ------------------------------------------------------------------
  void addReward({int coins = 0, int hints = 0, int undos = 0}) {
    this.coins += coins;
    this.hints += hints;
    this.undos += undos;
    _changed();
  }

  bool spendCoins(int c) {
    if (coins < c) return false;
    coins -= c;
    _changed();
    return true;
  }

  bool useUndo() {
    if (undos <= 0) return false;
    undos--;
    _changed();
    return true;
  }

  bool useHint() {
    if (hints <= 0) return false;
    hints--;
    _changed();
    return true;
  }

  // ------------------------------------------------------------------
  // Tema
  // ------------------------------------------------------------------
  bool buyTheme(GameTheme t) {
    if (ownedThemes.contains(t.id)) return true;
    if (!spendCoins(t.price)) return false;
    ownedThemes.add(t.id);
    themeId = t.id;
    _changed();
    return true;
  }

  void equipTheme(String id) {
    if (!ownedThemes.contains(id)) return;
    themeId = id;
    _changed();
  }

  // ------------------------------------------------------------------
  // Seviye ilerlemesi
  // ------------------------------------------------------------------
  int starsFor(int levelNum) {
    final i = levelNum - 1;
    if (i < 0 || i >= stars.length) return 0;
    return stars[i];
  }

  int get totalStars => stars.fold<int>(0, (a, b) => a + b);

  int levelReward(int levelNum, int starsEarned) {
    int r = 10 + starsEarned * 5;
    if (levelNum % 10 == 0) r *= 2;
    return r;
  }

  /// Seviye kazanıldı. Verilen coin miktarını döndürür.
  int completeLevel({required int levelNum, required int starsEarned, required int pours}) {
    final idx = levelNum - 1;
    while (stars.length <= idx) {
      stars.add(0);
    }
    if (starsEarned > stars[idx]) stars[idx] = starsEarned;
    if (levelNum >= level) level = levelNum + 1;
    final reward = levelReward(levelNum, starsEarned);
    coins += reward;
    totalWins++;
    totalPours += pours;
    _questEvent(QuestType.win, 1);
    _questEvent(QuestType.stars, starsEarned);
    _questEvent(QuestType.pours, pours);
    _changed();
    return reward;
  }

  bool get dailyChallengeDone => dailyChallengeDate == today;

  /// Günlük meydan okuma kazanıldı: 100 coin + 1 ipucu.
  int completeDaily({required int pours}) {
    if (dailyChallengeDone) return 0;
    dailyChallengeDate = today;
    dailyChallengeWins++;
    totalWins++;
    totalPours += pours;
    coins += 100;
    hints += 1;
    _questEvent(QuestType.daily, 1);
    _questEvent(QuestType.pours, pours);
    _changed();
    return 100;
  }

  // ------------------------------------------------------------------
  // Günlük giriş ödülü
  // ------------------------------------------------------------------
  bool get canClaimDaily => lastClaimDate != today;

  /// Seri koptu mu? (dün alınmadıysa ve bugün de alınmadıysa)
  bool get streakBroken =>
      dailyStreak > 0 &&
      lastClaimDate.isNotEmpty &&
      lastClaimDate != today &&
      lastClaimDate != yesterday;

  /// Takvimde bugün alınacak günün indeksi (0..6).
  int get nextDailyIndex {
    if (lastClaimDate.isEmpty || streakBroken) return 0;
    if (lastClaimDate == today) return (dailyStreak - 1) % 7;
    return dailyStreak % 7;
  }

  /// Ödülü alır; verilen ödülü döndürür (alınamazsa null).
  DailyReward? claimDaily() {
    if (!canClaimDaily) return null;
    if (lastClaimDate.isEmpty || streakBroken) {
      dailyStreak = 1;
    } else {
      dailyStreak += 1;
    }
    lastClaimDate = today;
    if (dailyStreak > bestStreak) bestStreak = dailyStreak;
    final r = kDailyRewards[(dailyStreak - 1) % 7];
    coins += r.coins;
    hints += r.hints;
    undos += r.undos;
    _changed();
    return r;
  }

  /// Reklam izleyerek seriyi kurtar.
  void restoreStreak() {
    if (!streakBroken) return;
    lastClaimDate = yesterday;
    _changed();
  }

  // ------------------------------------------------------------------
  // Çark
  // ------------------------------------------------------------------
  bool get freeSpinAvailable => lastSpinDate != today;

  int get extraSpinsLeft {
    final used = extraSpinDate == today ? extraSpinCount : 0;
    final left = Config.extraSpinsPerDay - used;
    return left < 0 ? 0 : left;
  }

  void consumeSpin({required bool extra}) {
    if (extra) {
      if (extraSpinDate != today) {
        extraSpinDate = today;
        extraSpinCount = 0;
      }
      extraSpinCount++;
    } else {
      lastSpinDate = today;
    }
    _questEvent(QuestType.spin, 1);
    _changed();
  }

  // ------------------------------------------------------------------
  // Reklamla bedava coin
  // ------------------------------------------------------------------
  int get coinAdsLeft {
    final used = adCoinDate == today ? adCoinCount : 0;
    final left = Config.freeCoinAdsPerDay - used;
    return left < 0 ? 0 : left;
  }

  void recordCoinAd() {
    if (adCoinDate != today) {
      adCoinDate = today;
      adCoinCount = 0;
    }
    adCoinCount++;
    _changed();
  }

  // ------------------------------------------------------------------
  // Günlük görevler
  // ------------------------------------------------------------------
  static int questRewardFor(QuestType t) {
    switch (t) {
      case QuestType.win:
        return 40;
      case QuestType.stars:
        return 40;
      case QuestType.pours:
        return 30;
      case QuestType.daily:
        return 60;
      case QuestType.spin:
        return 25;
    }
  }

  void _ensureQuests() {
    final t = today;
    if (questDate == t && questTypes.length == 3) return;
    questDate = t;
    final r = Random(int.parse(t.replaceAll('-', '')));
    final others = <QuestType>[QuestType.stars, QuestType.pours, QuestType.daily, QuestType.spin]..shuffle(r);
    final types = <QuestType>[QuestType.win, others[0], others[1]];
    questTypes = types.map((e) => e.index).toList();
    questTargets = types.map((e) {
      switch (e) {
        case QuestType.win:
          return 3 + r.nextInt(3);
        case QuestType.stars:
          return 6 + r.nextInt(5);
        case QuestType.pours:
          return 50 + r.nextInt(4) * 10;
        case QuestType.daily:
          return 1;
        case QuestType.spin:
          return 1;
      }
    }).toList();
    questProgress = <int>[0, 0, 0];
    questClaimed = <int>[0, 0, 0];
    questBonusClaimed = false;
  }

  void _questEvent(QuestType type, int amount) {
    _ensureQuests();
    for (int i = 0; i < questTypes.length; i++) {
      if (questTypes[i] == type.index && questClaimed[i] == 0) {
        questProgress[i] = min(questTargets[i], questProgress[i] + amount);
      }
    }
  }

  QuestType questType(int i) => QuestType.values[questTypes[i]];

  bool questDone(int i) => questProgress[i] >= questTargets[i];

  bool get allQuestsClaimed => questClaimed.every((e) => e == 1);

  /// Tamamlanmış ve alınmamış görev var mı (kırmızı nokta için).
  bool get questClaimable {
    for (int i = 0; i < questTypes.length; i++) {
      if (questDone(i) && questClaimed[i] == 0) return true;
    }
    return allQuestsClaimed && !questBonusClaimed;
  }

  int claimQuest(int i) {
    if (!questDone(i) || questClaimed[i] == 1) return 0;
    questClaimed[i] = 1;
    final r = questRewardFor(questType(i));
    coins += r;
    _changed();
    return r;
  }

  bool claimQuestBonus() {
    if (!allQuestsClaimed || questBonusClaimed) return false;
    questBonusClaimed = true;
    coins += 80;
    hints += 1;
    _changed();
    return true;
  }

  // ------------------------------------------------------------------
  // Başarımlar
  // ------------------------------------------------------------------
  static final List<Achievement> achievements = <Achievement>[
    Achievement('wins_1', 'ach_wins', 1, 30, (s) => s.totalWins),
    Achievement('wins_25', 'ach_wins', 25, 100, (s) => s.totalWins),
    Achievement('wins_100', 'ach_wins', 100, 250, (s) => s.totalWins),
    Achievement('wins_500', 'ach_wins', 500, 800, (s) => s.totalWins),
    Achievement('stars_50', 'ach_stars', 50, 100, (s) => s.totalStars),
    Achievement('stars_300', 'ach_stars', 300, 400, (s) => s.totalStars),
    Achievement('reach_30', 'ach_reach', 30, 200, (s) => s.level),
    Achievement('reach_100', 'ach_reach', 100, 600, (s) => s.level),
    Achievement('streak_7', 'ach_streak', 7, 150, (s) => s.bestStreak),
    Achievement('streak_30', 'ach_streak', 30, 700, (s) => s.bestStreak),
    Achievement('daily_5', 'ach_daily', 5, 150, (s) => s.dailyChallengeWins),
    Achievement('daily_30', 'ach_daily', 30, 800, (s) => s.dailyChallengeWins),
    Achievement('pours_1000', 'ach_pours', 1000, 200, (s) => s.totalPours),
  ];

  bool achClaimable(Achievement a) =>
      !achClaimed.contains(a.id) && a.progress(this) >= a.target;

  bool get anyAchClaimable => achievements.any(achClaimable);

  bool claimAchievement(Achievement a) {
    if (!achClaimable(a)) return false;
    achClaimed.add(a.id);
    coins += a.reward;
    _changed();
    return true;
  }

  // ------------------------------------------------------------------
  // Kırmızı nokta göstergeleri
  // ------------------------------------------------------------------
  bool get rewardsBadge =>
      canClaimDaily || freeSpinAvailable || questClaimable || anyAchClaimable;

  // ------------------------------------------------------------------
  // İlerlemeyi sıfırla (ayarlar > sıfırla)
  // ------------------------------------------------------------------
  Future<void> resetProgress() async {
    coins = 100;
    hints = 2;
    undos = 3;
    level = 1;
    stars = <int>[];
    totalWins = 0;
    totalPours = 0;
    bestStreak = 0;
    dailyChallengeWins = 0;
    dailyChallengeDate = '';
    lastClaimDate = '';
    dailyStreak = 0;
    lastSpinDate = '';
    achClaimed = <String>{};
    questDate = '';
    _ensureQuests();
    _changed();
  }
}
