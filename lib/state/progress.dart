import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/badges.dart';
import '../data/course.dart';

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// İki gün anahtarı arasındaki tam gün farkı (saat dilimi/yaz saatinden etkilenmez).
int daysBetween(String fromKey, String toKey) {
  DateTime p(String k) {
    final s = k.split('-').map(int.parse).toList();
    return DateTime.utc(s[0], s[1], s[2]);
  }

  return p(toKey).difference(p(fromKey)).inDays;
}

/// Kelime kartı tekrar aralıkları (gün), güç seviyesine göre.
const reviewIntervalDays = [1, 1, 3, 7, 14, 30];

class WordStat {
  int strength; // 0..5
  int seen;
  int wrong;
  int lastSeenMs;
  int dueMs; // bir sonraki kart tekrarı zamanı (0 = hemen)
  WordStat({this.strength = 0, this.seen = 0, this.wrong = 0, this.lastSeenMs = 0, this.dueMs = 0});

  Map<String, dynamic> toJson() => {'s': strength, 'n': seen, 'w': wrong, 't': lastSeenMs, 'd': dueMs};
  factory WordStat.fromJson(Map<String, dynamic> j) => WordStat(
      strength: j['s'] ?? 0, seen: j['n'] ?? 0, wrong: j['w'] ?? 0, lastSeenMs: j['t'] ?? 0, dueMs: j['d'] ?? 0);

  /// Zamanla zayıflayan "güç" (aralıklı tekrar mantığı).
  double effectiveStrength(DateTime now) {
    if (seen == 0) return 0;
    final days = now.difference(DateTime.fromMillisecondsSinceEpoch(lastSeenMs)).inHours / 24.0;
    final halfLife = pow(2, strength).toDouble(); // gün
    return (strength * pow(0.5, days / halfLife)).toDouble();
  }

  bool isDue(DateTime now) => seen > 0 && dueMs <= now.millisecondsSinceEpoch;
}

enum CardRating { again, hard, good }

class Progress extends ChangeNotifier {
  static const maxHearts = 5;
  static const heartRegenMinutes = 30;
  static const maxFreezes = 2;

  SharedPreferences? _prefs;

  int totalXp = 0;
  int streak = 0;
  String? lastActiveDay;
  int hearts = maxHearts;
  int heartsUpdatedMs = 0;
  bool unlimitedHearts = false;
  int dailyGoal = 30;
  double speechRate = 0.5;
  String? voiceName; // seçilen TTS sesi
  String? voiceLocale;
  bool soundEffects = true;
  Map<String, int> dailyXp = {};
  Map<String, int> unitLessons = {}; // unitId -> tamamlanan ders sayısı
  Map<String, WordStat> words = {};
  Map<String, int> mistakeSentences = {}; // sentence en -> hata sayısı
  int lessonsDone = 0;
  int perfectLessons = 0;

  // Seri dondurma ve rozetler
  int streakFreezes = 0;
  int freezesUsedLast = 0; // son seride kaç dondurma harcandı (bilgi amaçlı)
  int cardsReviewed = 0;
  int scenariosDone = 0;
  int aiChats = 0;
  int pronSessions = 0;
  int bestPronunciation = 0; // %
  int examsPassed = 0;
  Set<String> earnedBadges = {};
  final List<Achievement> pendingBadges = []; // arayüzde gösterilecek yeni rozetler

  // Hatırlatma
  bool reminderOn = false;
  int reminderHour = 20;
  int reminderMinute = 0;

  // Serbest sohbet (yapay zekâ)
  String aiProvider = 'claude'; // 'claude' | 'custom'
  String apiKey = ''; // Claude API anahtarı (yalnızca bu telefonda saklanır)
  String customBaseUrl = 'http://192.168.1.10:11434/v1';
  String customModel = '';
  String customKey = '';

  /// Kullanıcı XP kazandığında çağrılır (ör. hatırlatmaları yeniden planlamak için).
  VoidCallback? onActivity;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString('progress_v1');
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        totalXp = j['xp'] ?? 0;
        streak = j['streak'] ?? 0;
        lastActiveDay = j['last'];
        hearts = j['hearts'] ?? maxHearts;
        heartsUpdatedMs = j['heartsT'] ?? 0;
        unlimitedHearts = j['unlimited'] ?? false;
        dailyGoal = j['goal'] ?? 30;
        speechRate = (j['rate'] ?? 0.5).toDouble();
        soundEffects = j['sfx'] ?? true;
        dailyXp = Map<String, int>.from(j['daily'] ?? {});
        unitLessons = Map<String, int>.from(j['units'] ?? {});
        mistakeSentences = Map<String, int>.from(j['mist'] ?? {});
        lessonsDone = j['lessons'] ?? 0;
        perfectLessons = j['perfect'] ?? 0;
        words = (j['words'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, WordStat.fromJson(Map<String, dynamic>.from(v))));
        voiceName = j['voice'];
        voiceLocale = j['voiceLoc'];
        apiKey = j['apiKey'] ?? '';
        streakFreezes = j['freezes'] ?? 0;
        freezesUsedLast = j['freezesUsed'] ?? 0;
        cardsReviewed = j['cards'] ?? 0;
        scenariosDone = j['scen'] ?? 0;
        aiChats = j['aiChats'] ?? 0;
        pronSessions = j['pron'] ?? 0;
        bestPronunciation = j['pronBest'] ?? 0;
        examsPassed = j['exams'] ?? 0;
        earnedBadges = Set<String>.from(j['badges'] ?? const []);
        reminderOn = j['remOn'] ?? false;
        reminderHour = j['remH'] ?? 20;
        reminderMinute = j['remM'] ?? 0;
        aiProvider = j['aiProv'] ?? 'claude';
        customBaseUrl = j['cUrl'] ?? customBaseUrl;
        customModel = j['cModel'] ?? '';
        customKey = j['cKey'] ?? '';
        final schema = j['schema'] ?? 1;
        if (schema < 2) {
          // v1'de ünitelerde 4 ders vardı; bitmiş üniteler sınavı da geçmiş sayılır.
          unitLessons.updateAll((k, v) => v >= 4 ? Unit.lessonCount : v);
          speechRate = 0.5;
        }
        if (schema < 3) {
          // Eski kayıtlardaki geçilmiş sınavları say (rozetler için).
          examsPassed = unitLessons.values.where((v) => v >= Unit.lessonCount).length;
        }
      } catch (_) {/* bozuk kayıt: sıfırdan başla */}
    }
    // Daha önce kazanılmış rozetleri sessizce işaretle (açılışta bildirim yağmuru olmasın).
    earnedBadges.addAll(badges.where((b) => b.earned(this)).map((b) => b.id));
    _regenHearts();
  }

  Future<void> _save() async {
    await _prefs?.setString(
      'progress_v1',
      jsonEncode({
        'schema': 3,
        'voice': voiceName,
        'voiceLoc': voiceLocale,
        'apiKey': apiKey,
        'xp': totalXp,
        'streak': streak,
        'last': lastActiveDay,
        'hearts': hearts,
        'heartsT': heartsUpdatedMs,
        'unlimited': unlimitedHearts,
        'goal': dailyGoal,
        'rate': speechRate,
        'sfx': soundEffects,
        'daily': dailyXp,
        'units': unitLessons,
        'mist': mistakeSentences,
        'lessons': lessonsDone,
        'perfect': perfectLessons,
        'words': words.map((k, v) => MapEntry(k, v.toJson())),
        'freezes': streakFreezes,
        'freezesUsed': freezesUsedLast,
        'cards': cardsReviewed,
        'scen': scenariosDone,
        'aiChats': aiChats,
        'pron': pronSessions,
        'pronBest': bestPronunciation,
        'exams': examsPassed,
        'badges': earnedBadges.toList(),
        'remOn': reminderOn,
        'remH': reminderHour,
        'remM': reminderMinute,
        'aiProv': aiProvider,
        'cUrl': customBaseUrl,
        'cModel': customModel,
        'cKey': customKey,
      }),
    );
  }

  void _commit() {
    _checkBadges();
    _save();
    notifyListeners();
  }

  void _checkBadges() {
    for (final b in badges) {
      if (!earnedBadges.contains(b.id) && b.earned(this)) {
        earnedBadges.add(b.id);
        pendingBadges.add(b);
      }
    }
  }

  // ---------- Canlar ----------
  void _regenHearts() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (hearts >= maxHearts) {
      heartsUpdatedMs = now;
      return;
    }
    final step = heartRegenMinutes * 60 * 1000;
    final gained = (now - heartsUpdatedMs) ~/ step;
    if (gained > 0) {
      hearts = min(maxHearts, hearts + gained);
      heartsUpdatedMs = hearts >= maxHearts ? now : heartsUpdatedMs + gained * step;
    }
  }

  int get currentHearts {
    _regenHearts();
    return hearts;
  }

  Duration? get nextHeartIn {
    _regenHearts();
    if (hearts >= maxHearts) return null;
    final next = heartsUpdatedMs + heartRegenMinutes * 60 * 1000;
    return Duration(milliseconds: max(0, next - DateTime.now().millisecondsSinceEpoch));
  }

  void loseHeart() {
    if (unlimitedHearts) return;
    _regenHearts();
    if (hearts >= maxHearts) heartsUpdatedMs = DateTime.now().millisecondsSinceEpoch;
    hearts = max(0, hearts - 1);
    _commit();
  }

  void gainHeart() {
    _regenHearts();
    hearts = min(maxHearts, hearts + 1);
    _commit();
  }

  bool get canStartLesson => unlimitedHearts || currentHearts > 0;

  // ---------- Seri, dondurma ve XP ----------
  int get todayXp => dailyXp[dayKey(DateTime.now())] ?? 0;

  /// Son aktif günden bu yana kaçırılan gün sayısı (dün çalıştıysan 0).
  int get _missedDays {
    if (lastActiveDay == null) return 0;
    return max(0, daysBetween(lastActiveDay!, dayKey(DateTime.now())) - 1);
  }

  int get displayStreak {
    if (lastActiveDay == null) return 0;
    return _missedDays <= streakFreezes ? streak : 0;
  }

  /// Seri şu an dondurma sayesinde mi korunuyor?
  bool get streakProtected => lastActiveDay != null && _missedDays > 0 && _missedDays <= streakFreezes;

  bool get practicedToday => lastActiveDay == dayKey(DateTime.now());

  void _addXp(int xp) {
    final today = dayKey(DateTime.now());
    if (lastActiveDay != today) {
      if (lastActiveDay == null) {
        streak = 1;
      } else {
        final missed = _missedDays;
        if (missed == 0) {
          streak++;
        } else if (missed <= streakFreezes && streak > 0) {
          streakFreezes -= missed; // dondurma kullanıldı, seri devam
          freezesUsedLast += missed;
          streak++;
        } else {
          streak = 1;
          freezesUsedLast = 0;
        }
      }
      lastActiveDay = today;
      // Her 7 günlük seride bir dondurma kazanılır (en fazla 2).
      if (streak % 7 == 0 && streakFreezes < maxFreezes) streakFreezes++;
    }
    totalXp += xp;
    dailyXp[today] = (dailyXp[today] ?? 0) + xp;
    onActivity?.call();
  }

  /// Pratik etkinliklerinden (kart, telaffuz, sohbet) XP ekler.
  int addActivityXp(int xp) {
    _addXp(xp);
    _commit();
    return xp;
  }

  List<MapEntry<String, int>> lastDays(int n) {
    final now = DateTime.now();
    return List.generate(n, (i) {
      final d = now.subtract(Duration(days: n - 1 - i));
      return MapEntry(dayKey(d), dailyXp[dayKey(d)] ?? 0);
    });
  }

  // ---------- Kurs ilerlemesi ----------
  int lessonsCompleted(String unitId) => unitLessons[unitId] ?? 0;

  bool unitUnlocked(int index) {
    if (index == 0) return true;
    return lessonsCompleted(course[index - 1].id) >= Unit.lessonCount;
  }

  bool lessonUnlocked(int unitIndex, int lessonIndex) =>
      unitUnlocked(unitIndex) && lessonsCompleted(course[unitIndex].id) >= lessonIndex;

  /// (unitIndex, lessonIndex) sıradaki ders; kurs bittiyse null.
  (int, int)? get currentLesson {
    for (var u = 0; u < course.length; u++) {
      final done = lessonsCompleted(course[u].id);
      if (done < Unit.lessonCount) return (u, done);
    }
    return null;
  }

  int get completedUnits => course.where((u) => lessonsCompleted(u.id) >= Unit.lessonCount).length;

  // ---------- Kelime istatistikleri ----------
  void recordWord(String en, bool correct) {
    final s = words.putIfAbsent(en, () => WordStat());
    final now = DateTime.now().millisecondsSinceEpoch;
    s.seen++;
    s.lastSeenMs = now;
    if (correct) {
      s.strength = min(5, s.strength + 1);
      // Derste doğru bilinen kelimenin kart tekrarını erkene çekme.
      s.dueMs = max(s.dueMs, now + reviewIntervalDays[s.strength] * Duration.millisecondsPerDay);
    } else {
      s.wrong++;
      s.strength = max(0, s.strength - 1);
      s.dueMs = now; // yanlışsa hemen tekrar listesine
    }
  }

  /// Kelime kartı değerlendirmesi (aralıklı tekrar).
  void rateCard(String en, CardRating r) {
    final s = words.putIfAbsent(en, () => WordStat());
    final now = DateTime.now().millisecondsSinceEpoch;
    s.seen++;
    s.lastSeenMs = now;
    const day = Duration.millisecondsPerDay;
    switch (r) {
      case CardRating.again:
        s.wrong++;
        s.strength = max(0, s.strength - 1);
        s.dueMs = now + 10 * 60 * 1000; // 10 dk sonra
      case CardRating.hard:
        s.dueMs = now + max(day ~/ 2, reviewIntervalDays[s.strength] * day ~/ 2);
      case CardRating.good:
        s.strength = min(5, s.strength + 1);
        s.dueMs = now + reviewIntervalDays[s.strength] * day;
    }
    cardsReviewed++;
  }

  int get dueCardCount {
    final now = DateTime.now();
    return words.values.where((w) => w.isDue(now)).length;
  }

  void recordSentence(String en, bool correct) {
    if (correct) {
      final c = (mistakeSentences[en] ?? 0) - 1;
      if (c <= 0) {
        mistakeSentences.remove(en);
      } else {
        mistakeSentences[en] = c;
      }
    } else {
      mistakeSentences[en] = (mistakeSentences[en] ?? 0) + 1;
    }
  }

  bool isNewWord(String en) => (words[en]?.seen ?? 0) == 0;

  int get learnedWordCount => words.values.where((w) => w.seen > 0).length;

  int get mistakeCount =>
      mistakeSentences.length + words.values.where((w) => w.wrong > 0 && w.strength < 3).length;

  // ---------- Ders bitişi ----------
  /// Kazanılan XP'yi döner.
  int finishLesson({
    required int? unitIndex,
    required int? lessonIndex,
    required bool perfect,
    required bool practice,
  }) {
    var xp = practice ? 8 : 12;
    if (perfect) xp += 5;
    if (unitIndex != null && lessonIndex != null) {
      final id = course[unitIndex].id;
      if (lessonsCompleted(id) == lessonIndex) {
        unitLessons[id] = lessonIndex + 1;
        if (lessonIndex == Unit.examIndex) {
          examsPassed++;
          xp += 15; // sınav bonusu
        }
      } else {
        xp = (xp / 2).round(); // tekrar edilen ders
      }
    }
    if (practice) {
      _regenHearts();
      hearts = min(maxHearts, hearts + 1);
    }
    lessonsDone++;
    if (perfect) perfectLessons++;
    _addXp(xp);
    _commit();
    return xp;
  }

  void finishScenario() {
    scenariosDone++;
    addActivityXp(10);
  }

  void countAiChat() {
    aiChats++;
    _commit();
  }

  int finishPronunciation(int avgScore) {
    pronSessions++;
    bestPronunciation = max(bestPronunciation, avgScore);
    return addActivityXp(avgScore >= 80 ? 12 : 8);
  }

  /// Ders sırasında yapılan kelime/cümle kayıtlarını diske yazar.
  void flush() => _commit();

  // ---------- Ayarlar ----------
  void setUnlimitedHearts(bool v) {
    unlimitedHearts = v;
    _commit();
  }

  void setDailyGoal(int v) {
    dailyGoal = v;
    _commit();
  }

  void setSpeechRate(double v) {
    speechRate = v;
    _commit();
  }

  void setVoice(String? name, String? locale) {
    voiceName = name;
    voiceLocale = locale;
    _commit();
  }

  void setApiKey(String v) {
    apiKey = v.trim();
    _commit();
  }

  void setAiSettings({required String provider, String? baseUrl, String? model, String? key}) {
    aiProvider = provider;
    if (baseUrl != null) customBaseUrl = baseUrl.trim();
    if (model != null) customModel = model.trim();
    if (key != null) customKey = key.trim();
    _commit();
  }

  bool get aiConfigured =>
      aiProvider == 'claude' ? apiKey.isNotEmpty : (customBaseUrl.isNotEmpty && customModel.isNotEmpty);

  void setReminder({required bool on, int? hour, int? minute}) {
    reminderOn = on;
    if (hour != null) reminderHour = hour;
    if (minute != null) reminderMinute = minute;
    _commit();
    onActivity?.call();
  }

  void setSoundEffects(bool v) {
    soundEffects = v;
    _commit();
  }

  Future<void> reset() async {
    totalXp = 0;
    streak = 0;
    lastActiveDay = null;
    hearts = maxHearts;
    dailyXp = {};
    unitLessons = {};
    words = {};
    mistakeSentences = {};
    lessonsDone = 0;
    perfectLessons = 0;
    streakFreezes = 0;
    freezesUsedLast = 0;
    cardsReviewed = 0;
    scenariosDone = 0;
    aiChats = 0;
    pronSessions = 0;
    bestPronunciation = 0;
    examsPassed = 0;
    earnedBadges = {};
    pendingBadges.clear();
    _save();
    notifyListeners();
  }

  /// Geliştirme kolaylığı: tüm üniteleri aç.
  void unlockAll() {
    for (final u in course) {
      unitLessons[u.id] = Unit.lessonCount;
    }
    _commit();
  }
}

final progress = Progress();
