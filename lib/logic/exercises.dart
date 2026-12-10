import 'dart:math';

import '../data/course.dart';
import '../state/progress.dart';

enum ExType { choice, listenChoice, build, listenBuild, type, match }

class Exercise {
  final ExType type;
  final String instruction;
  final String prompt; // ekranda gösterilen metin
  final bool promptIsEnglish; // ipucu ve seslendirme için
  final String? speak; // seslendirilecek İngilizce metin
  final List<String> options; // çoktan seçmeli
  final List<String> tokens; // kelime bankası
  final List<String> accepted; // doğru kabul edilen cevaplar
  final List<(String, String)> pairs; // eşleştirme (en, tr)
  final List<String> wordKeys; // istatistik için ilgili kelimeler
  final String? sentenceKey; // istatistik için ilgili cümle
  final bool isNew;
  final bool answerIsEnglish; // build/type: cevap dili

  Exercise({
    required this.type,
    required this.instruction,
    this.prompt = '',
    this.promptIsEnglish = false,
    this.speak,
    this.options = const [],
    this.tokens = const [],
    this.accepted = const [],
    this.pairs = const [],
    this.wordKeys = const [],
    this.sentenceKey,
    this.isNew = false,
    this.answerIsEnglish = true,
  });

  String get displayAnswer => accepted.isEmpty ? '' : accepted.first;
}

// ---------------- Cevap karşılaştırma ----------------

const _contractions = {
  "i'm": 'i am', "you're": 'you are', "he's": 'he is', "she's": 'she is', "it's": 'it is',
  "we're": 'we are', "they're": 'they are', "don't": 'do not', "doesn't": 'does not',
  "isn't": 'is not', "aren't": 'are not', "can't": 'cannot', "what's": 'what is',
  "where's": 'where is', "baby's": 'baby is', "i've": 'i have', "won't": 'will not',
};

String normalize(String s) {
  var t = s.toLowerCase().replaceAll('’', "'").trim();
  t = t.replaceAll(RegExp(r'[.,!?;:"]'), ' ');
  final parts = t.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).map((p) => _contractions[p] ?? p);
  return parts.join(' ').replaceAll('can not', 'cannot');
}

/// Küçük bir yazım hatasına (1 harf) izin verir; sonuç: (doğru mu, yazım hatası var mı)
(bool, bool) checkAnswer(String given, List<String> accepted) {
  final g = normalize(given);
  if (g.isEmpty) return (false, false);
  for (final a in accepted) {
    if (normalize(a) == g) return (true, false);
  }
  for (final a in accepted) {
    final n = normalize(a);
    if (n.length > 4 && _levenshtein(n, g) == 1) return (true, true);
  }
  return (false, false);
}

int _levenshtein(String a, String b) {
  final m = List.generate(a.length + 1, (i) => List<int>.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    m[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    m[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      m[i][j] = min(min(m[i - 1][j] + 1, m[i][j - 1] + 1), m[i - 1][j - 1] + cost);
      // yer değiştirmiş iki harf (ör. "tabel") tek hata sayılır
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        m[i][j] = min(m[i][j], m[i - 2][j - 2] + 1);
      }
    }
  }
  return m[a.length][b.length];
}

List<String> tokenize(String s) =>
    s.replaceAll(RegExp(r'[.,!?]'), '').split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

// ---------------- Ders üretici ----------------

class LessonBuilder {
  final Random r;
  LessonBuilder([int? seed]) : r = Random(seed);

  List<Word> get _allWords => [for (final u in course) ...u.words];
  List<Sentence> get _allSentences => [for (final u in course) ...u.sentences];

  List<T> _pick<T>(List<T> list, int n) => (List<T>.of(list)..shuffle(r)).take(n).toList();

  List<Exercise> buildLesson(int unitIndex, int lessonIndex) {
    final unit = course[unitIndex];
    final half = unit.words.length ~/ 2;
    final out = <Exercise>[];
    switch (lessonIndex) {
      case 0:
      case 1:
        final ws = lessonIndex == 0 ? unit.words.sublist(0, half) : unit.words.sublist(half);
        final introduced = <String>{};
        // Her yeni kelime önce tanıtılır (seçmeli), sonra pekiştirilir.
        for (final w in ws) {
          out.add(_wordChoice(w, unit.words, toEnglish: true, markNew: true));
          introduced.add(w.en);
        }
        out.add(_match(_pick(ws, min(5, ws.length))));
        for (final w in _pick(ws, 2)) {
          out.add(_listenChoice(w, unit.words));
        }
        out.add(_wordChoice(ws[r.nextInt(ws.length)], unit.words, toEnglish: false));
        if (lessonIndex == 1) {
          out.add(_typeWord(ws[r.nextInt(ws.length)]));
        }
        // Kolay bir cümle
        out.add(_buildSentence(unit.sentences[r.nextInt(unit.sentences.length)], toEnglish: true));
        break;
      case 2:
        final ss = _pick(unit.sentences, 8);
        out.add(_buildSentence(ss[0], toEnglish: true));
        out.add(_buildSentence(ss[1], toEnglish: false));
        out.add(_listenBuild(ss[2]));
        out.add(_buildSentence(ss[3], toEnglish: true));
        out.add(_match(_pick(unit.words, 5)));
        out.add(_buildSentence(ss[4], toEnglish: false));
        out.add(_typeSentence(ss[5]));
        out.add(_listenBuild(ss[6]));
        out.add(_buildSentence(ss[7], toEnglish: true));
        break;
      case Unit.examIndex:
        // Ünite sınavı: 15 soru, ünitenin tüm içeriği, eşleştirme yok.
        final ss = List.of(unit.sentences)..shuffle(r);
        final ws = List.of(unit.words)..shuffle(r);
        Sentence s(int i) => ss[i % ss.length];
        out.addAll([
          _wordChoice(ws[0], unit.words, toEnglish: false),
          _typeWord(ws[1]),
          _buildSentence(s(0), toEnglish: true),
          _listenChoice(ws[2], unit.words),
          _typeSentence(s(1)),
          _buildSentence(s(2), toEnglish: false),
          _typeWord(ws[3]),
          _listenBuild(s(3)),
          _buildSentence(s(4), toEnglish: true),
          _typeSentence(s(5)),
          _wordChoice(ws[4], unit.words, toEnglish: true),
          _buildSentence(s(6), toEnglish: false),
          _listenBuild(s(7)),
          _typeWord(ws[5]),
          _typeSentence(s(8)),
        ]);
        break;
      default:
        final ss = _pick(unit.sentences, 6);
        final ws = _pick(unit.words, 6);
        out.addAll([
          _typeWord(ws[0]),
          _typeSentence(ss[0]),
          _listenBuild(ss[1]),
          _wordChoice(ws[1], unit.words, toEnglish: false),
          _buildSentence(ss[2], toEnglish: false),
          _match(_pick(unit.words, 5)),
          _typeSentence(ss[3]),
          _listenChoice(ws[2], unit.words),
          _typeWord(ws[3]),
          _buildSentence(ss[4], toEnglish: true),
          _typeSentence(ss[5]),
        ]);
        // önceki ünitelerden bir tekrar
        if (unitIndex > 0) {
          final prev = course[r.nextInt(unitIndex)];
          out.add(_buildSentence(prev.sentences[r.nextInt(prev.sentences.length)], toEnglish: true));
        }
    }
    return out;
  }

  /// Pratik: hatalar ve zayıflayan kelimeler (aralıklı tekrar).
  List<Exercise> buildPractice(Progress p, {bool listeningOnly = false}) {
    final now = DateTime.now();
    final seenWords = _allWords.where((w) => (p.words[w.en]?.seen ?? 0) > 0).toList()
      ..sort((a, b) => p.words[a.en]!.effectiveStrength(now).compareTo(p.words[b.en]!.effectiveStrength(now)));
    final unlockedSentences = <Sentence>[
      for (var i = 0; i < course.length; i++)
        if (p.lessonsCompleted(course[i].id) > 0) ...course[i].sentences
    ];
    if (seenWords.isEmpty) return [];

    final weak = seenWords.take(8).toList()..shuffle(r);
    final mistakes = _allSentences.where((s) => p.mistakeSentences.containsKey(s.en)).toList()..shuffle(r);
    final sentencePool = [...mistakes, ...(_pick(unlockedSentences, 6))];
    final out = <Exercise>[];

    if (listeningOnly) {
      for (final w in weak.take(4)) {
        out.add(_listenChoice(w, seenWords.length >= 4 ? seenWords : _allWords));
      }
      for (final s in sentencePool.take(6)) {
        out.add(_listenBuild(s));
      }
      out.shuffle(r);
      return out;
    }

    for (var i = 0; i < weak.length && i < 5; i++) {
      final w = weak[i];
      out.add(i.isEven ? _typeWord(w) : _wordChoice(w, seenWords.length >= 4 ? seenWords : _allWords, toEnglish: false));
    }
    if (weak.length >= 4) out.add(_match(weak.take(5).toList()));
    final seenSentences = <String>{};
    for (final s in sentencePool) {
      if (out.length >= 11) break;
      if (!seenSentences.add(s.en)) continue;
      final k = r.nextInt(3);
      out.add(k == 0 ? _typeSentence(s) : k == 1 ? _buildSentence(s, toEnglish: true) : _listenBuild(s));
    }
    out.shuffle(r);
    return out;
  }

  // ----- tekil alıştırma üreticileri -----

  Exercise _wordChoice(Word w, List<Word> pool, {required bool toEnglish, bool markNew = false}) {
    final distract = _pick(pool.where((x) => x.en != w.en && x.tr != w.tr).toList(), 3);
    final options = [w, ...distract]..shuffle(r);
    return Exercise(
      type: ExType.choice,
      instruction: toEnglish ? 'Doğru çeviriyi seç' : 'Bu kelimenin anlamı ne?',
      prompt: toEnglish ? w.tr : w.en,
      promptIsEnglish: !toEnglish,
      speak: toEnglish ? null : w.en,
      options: options.map((o) => toEnglish ? o.en : o.tr).toList(),
      accepted: [toEnglish ? w.en : w.tr],
      wordKeys: [w.en],
      isNew: markNew && progress.isNewWord(w.en),
    );
  }

  Exercise _listenChoice(Word w, List<Word> pool) {
    final distract = _pick(pool.where((x) => x.en != w.en).toList(), 3);
    final options = [w, ...distract]..shuffle(r);
    return Exercise(
      type: ExType.listenChoice,
      instruction: 'Duyduğun kelimeyi seç',
      speak: w.en,
      options: options.map((o) => o.en).toList(),
      accepted: [w.en],
      wordKeys: [w.en],
    );
  }

  Exercise _match(List<Word> ws) => Exercise(
        type: ExType.match,
        instruction: 'Eşleşen çiftlere dokun',
        pairs: ws.map((w) => (w.en, w.tr)).toList(),
        wordKeys: ws.map((w) => w.en).toList(),
      );

  Exercise _typeWord(Word w) => Exercise(
        type: ExType.type,
        instruction: 'İngilizcesini yaz',
        prompt: w.tr,
        accepted: [w.en, ...w.altEn, if (w.en.startsWith('to ')) w.en.substring(3)],
        wordKeys: [w.en],
      );

  Exercise _typeSentence(Sentence s) => Exercise(
        type: ExType.type,
        instruction: 'Bu cümleyi İngilizceye çevir',
        prompt: s.tr,
        accepted: [s.en, ...s.altEn],
        sentenceKey: s.en,
        wordKeys: _wordsIn(s.en),
      );

  Exercise _buildSentence(Sentence s, {required bool toEnglish}) {
    final answer = toEnglish ? s.en : s.tr;
    final tokens = tokenize(answer);
    final lowerTokens = tokens.map((t) => t.toLowerCase()).toSet();
    final others = _allSentences
        .where((x) => x.en != s.en)
        .expand((x) => tokenize(toEnglish ? x.en : x.tr))
        .where((t) => !lowerTokens.contains(t.toLowerCase()))
        .toSet()
        .toList();
    final bank = [...tokens, ..._pick(others, min(4, max(2, 8 - tokens.length)))]..shuffle(r);
    return Exercise(
      type: ExType.build,
      instruction: 'Bu cümleyi çevir',
      prompt: toEnglish ? s.tr : s.en,
      promptIsEnglish: !toEnglish,
      speak: toEnglish ? null : s.en,
      tokens: bank,
      accepted: toEnglish ? [s.en, ...s.altEn] : [s.tr, ...s.altTr],
      answerIsEnglish: toEnglish,
      sentenceKey: s.en,
      wordKeys: _wordsIn(s.en),
    );
  }

  Exercise _listenBuild(Sentence s) {
    final tokens = tokenize(s.en);
    final lower = tokens.map((t) => t.toLowerCase()).toSet();
    final others = _allSentences
        .expand((x) => tokenize(x.en))
        .where((t) => !lower.contains(t.toLowerCase()))
        .toSet()
        .toList();
    final bank = [...tokens, ..._pick(others, 3)]..shuffle(r);
    return Exercise(
      type: ExType.listenBuild,
      instruction: 'Duyduğunu oluştur',
      speak: s.en,
      tokens: bank,
      accepted: [s.en],
      sentenceKey: s.en,
      wordKeys: _wordsIn(s.en),
    );
  }

  List<String> _wordsIn(String en) {
    final ts = tokenize(en.toLowerCase()).toSet();
    return _allWords
        .where((w) {
          final base = w.en.replaceFirst('to ', '');
          return base.contains(' ') ? en.toLowerCase().contains(base) : ts.contains(base);
        })
        .map((w) => w.en)
        .toList();
  }
}
