import 'dart:math';

import 'package:flutter/material.dart';

import '../data/course.dart';
import '../logic/pronunciation.dart';
import '../state/progress.dart';
import 'common.dart';
import 'voice_input.dart';

/// en -> (kelime, ünite)
final Map<String, (Word, Unit)> wordIndex = {
  for (final u in course)
    for (final w in u.words) w.en: (w, u),
};

/// Kelimenin geçtiği örnek bir cümle.
Sentence? exampleFor(Word w, Unit u) {
  final base = w.en.replaceFirst('to ', '').toLowerCase();
  for (final s in [...u.sentences, for (final x in course) ...x.sentences]) {
    final t = ' ${s.en.toLowerCase().replaceAll(RegExp(r"[.,!?]"), '')} ';
    if (t.contains(' $base ')) return s;
  }
  return null;
}

// ======================= KELİME KARTLARI =======================
class FlashcardScreen extends StatefulWidget {
  final bool extra; // tekrar zamanı gelmemiş olsa da zayıf kelimeleri çalış
  const FlashcardScreen({super.key, this.extra = false});

  static List<String> buildQueue({bool extra = false}) {
    final now = DateTime.now();
    final seen = progress.words.entries.where((e) => e.value.seen > 0 && wordIndex.containsKey(e.key)).toList();
    if (!extra) {
      final due = seen.where((e) => e.value.isDue(now)).toList()
        ..sort((a, b) => a.value.dueMs.compareTo(b.value.dueMs));
      return due.take(20).map((e) => e.key).toList();
    }
    seen.sort((a, b) => a.value.effectiveStrength(now).compareTo(b.value.effectiveStrength(now)));
    return seen.take(12).map((e) => e.key).toList()..shuffle();
  }

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  late final List<String> queue = FlashcardScreen.buildQueue(extra: widget.extra);
  late final int total = queue.length;
  final Set<String> againOnce = {};
  int pos = 0;
  int reviewed = 0;
  int known = 0;
  bool flipped = false;
  bool finished = false;
  int earnedXp = 0;

  @override
  void initState() {
    super.initState();
    if (queue.isNotEmpty) _speakCurrent();
  }

  void _speakCurrent() => Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted && pos < queue.length) Speech.say(wordIndex[queue[pos]]!.$1.en);
      });

  void _rate(CardRating r) {
    final en = queue[pos];
    progress.rateCard(en, r);
    reviewed++;
    if (r == CardRating.good) known++;
    if (r == CardRating.again && againOnce.add(en)) queue.add(en); // oturum sonunda bir kez daha
    if (pos + 1 >= queue.length) {
      earnedXp = progress.addActivityXp(min(15, 4 + reviewed ~/ 2));
      setState(() => finished = true);
      return;
    }
    setState(() {
      pos++;
      flipped = false;
    });
    _speakCurrent();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Kelime kartları', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(child: queue.isEmpty ? _empty() : (finished ? _done() : _card())),
    );
  }

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('🎉', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 10),
            const Text('Bugün tekrar edilecek kart yok!',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Yeni kelimeler öğrendikçe kartlar burada birikir.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 20),
            if (progress.learnedWordCount > 0)
              ChunkyButton(
                label: 'Yine de çalış',
                onPressed: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute(builder: (_) => const FlashcardScreen(extra: true))),
              ),
          ]),
        ),
      );

  Widget _done() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Spacer(),
          const Text('🃏', style: TextStyle(fontSize: 80)),
          const SizedBox(height: 12),
          const Text('Kartlar bitti!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.primary)),
          const SizedBox(height: 10),
          Text('$reviewed kart • $known tanesini biliyordun • +$earnedXp XP',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text('Bildiğin kartlar daha seyrek, zorlandıkların daha sık karşına çıkacak.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          const Spacer(),
          ChunkyButton(label: 'Tamam', onPressed: () => Navigator.of(context).pop()),
        ]),
      );

  Widget _card() {
    final (w, u) = wordIndex[queue[pos]]!;
    final ex = exampleFor(w, u);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: pos / queue.length,
            minHeight: 10,
            backgroundColor: AppColors.line,
          ),
        ),
        const SizedBox(height: 6),
        Text('${pos + 1} / ${queue.length}', style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => flipped = !flipped),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
              child: Container(
                key: ValueKey('$pos-$flipped'),
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: flipped ? u.color.withValues(alpha: .08) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: flipped ? u.color : AppColors.line, width: 3),
                  boxShadow: const [BoxShadow(color: AppColors.line, offset: Offset(0, 6))],
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(u.emoji, style: const TextStyle(fontSize: 30)),
                  const SizedBox(height: 12),
                  Text(w.en,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
                  IconButton(
                    iconSize: 34,
                    icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary),
                    onPressed: () => Speech.say(w.en),
                  ),
                  if (!flipped)
                    const Text('Anlamını düşün, sonra karta dokun',
                        style: TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic)),
                  if (flipped) ...[
                    const Divider(height: 28),
                    Text(w.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: u.color)),
                    if (ex != null) ...[
                      const SizedBox(height: 16),
                      GestureDetector(
                        onTap: () => Speech.say(ex.en),
                        child: Text('"${ex.en}"',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 17, fontStyle: FontStyle.italic)),
                      ),
                      const SizedBox(height: 4),
                      Text(ex.tr, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                    ],
                  ],
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (!flipped)
          ChunkyButton(label: 'Cevabı göster', onPressed: () => setState(() => flipped = true))
        else
          Row(children: [
            Expanded(
              child: ChunkyButton(
                  label: 'Bilmiyorum',
                  color: AppColors.bad,
                  shadow: AppColors.badDark,
                  onPressed: () => _rate(CardRating.again)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChunkyButton(
                  label: 'Zor',
                  color: AppColors.gold,
                  shadow: const Color(0xFFD69E00),
                  onPressed: () => _rate(CardRating.hard)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChunkyButton(
                  label: 'Biliyorum',
                  color: AppColors.good,
                  shadow: AppColors.goodDark,
                  onPressed: () => _rate(CardRating.good)),
            ),
          ]),
      ]),
    );
  }
}

// ======================= TELAFFUZ =======================
class PronunciationScreen extends StatefulWidget {
  const PronunciationScreen({super.key});

  static List<Sentence> buildSet([Random? r]) {
    final pool = <Sentence>[
      for (final u in course)
        if (progress.lessonsCompleted(u.id) > 0) ...u.sentences
    ];
    if (pool.isEmpty) pool.addAll(course.first.sentences);
    pool.shuffle(r);
    return pool.take(8).toList();
  }

  @override
  State<PronunciationScreen> createState() => _PronunciationScreenState();
}

class _PronunciationScreenState extends State<PronunciationScreen> {
  final sentences = PronunciationScreen.buildSet();
  final voice = VoiceInput();
  final best = <int>[];
  int pos = 0;
  bool listening = false;
  String heard = '';
  PronResult? result;
  bool finished = false;
  int earnedXp = 0;

  Sentence get s => sentences[pos];

  @override
  void initState() {
    super.initState();
    best.addAll(List.filled(sentences.length, 0));
  }

  @override
  void dispose() {
    voice.cancel();
    Speech.stop();
    super.dispose();
  }

  Future<void> _mic() async {
    if (listening) {
      await voice.stop();
      return;
    }
    await Speech.stop();
    setState(() {
      heard = '';
      result = null;
      listening = true;
    });
    final ok = await voice.start(
      onResult: (words, isFinal) {
        if (!mounted) return;
        setState(() => heard = words);
        if (isFinal) _evaluate();
      },
      onStop: () {
        if (mounted && listening) _evaluate();
      },
    );
    if (!ok && mounted) {
      setState(() => listening = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(micUnavailableMessage)));
    }
  }

  void _evaluate() {
    if (!listening) return;
    final r = scorePronunciation(s.en, heard);
    feedbackHaptic(r.score >= 80);
    setState(() {
      listening = false;
      result = heard.trim().isEmpty ? null : r;
      if (result != null) best[pos] = max(best[pos], r.score);
    });
  }

  void _next() {
    if (pos + 1 >= sentences.length) {
      final avg = (best.reduce((a, b) => a + b) / best.length).round();
      earnedXp = progress.finishPronunciation(avg);
      setState(() => finished = true);
      return;
    }
    setState(() {
      pos++;
      heard = '';
      result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Text('Telaffuz pratiği', style: TextStyle(fontWeight: FontWeight.w800))),
      body: SafeArea(child: finished ? _done() : _body()),
    );
  }

  Widget _done() {
    final avg = (best.reduce((a, b) => a + b) / best.length).round();
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        const Spacer(),
        Text(avg >= 80 ? '🎙️' : '💪', style: const TextStyle(fontSize: 80)),
        const SizedBox(height: 12),
        Text('Ortalama: %$avg',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: AppColors.primary)),
        const SizedBox(height: 8),
        Text('+$earnedXp XP', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(avg >= 80 ? 'Çok net konuşuyorsun!' : 'Kırmızı kelimeleri yavaş dinleyip tekrar etmeyi dene.',
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        const Spacer(),
        ChunkyButton(label: 'Tamam', onPressed: () => Navigator.of(context).pop()),
      ]),
    );
  }

  Widget _body() {
    final r = result;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
              value: pos / sentences.length, minHeight: 10, backgroundColor: AppColors.line),
        ),
        const SizedBox(height: 20),
        const Text('Bu cümleyi sesli söyle', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line, width: 2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (r == null)
              Text(s.en, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.35))
            else
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (var i = 0; i < r.targetWords.length; i++)
                  Text(r.targetWords[i],
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: r.matched[i] ? AppColors.good : AppColors.bad,
                        decoration: r.matched[i] ? null : TextDecoration.underline,
                        decorationColor: AppColors.bad,
                      )),
              ]),
            const SizedBox(height: 6),
            Text(s.tr, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
            const SizedBox(height: 8),
            Row(children: [
              TextButton.icon(
                  onPressed: () => Speech.say(s.en),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Dinle')),
              TextButton.icon(
                  onPressed: () => Speech.say(s.en, slow: true),
                  icon: const Icon(Icons.slow_motion_video_rounded),
                  label: const Text('Yavaş')),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        if (listening)
          Text(heard.isEmpty ? 'Dinliyorum…' : '“$heard”',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: AppColors.muted)),
        if (!listening && r != null) ...[
          Text('%${r.score}',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  color: r.score >= 80 ? AppColors.good : (r.score >= 50 ? AppColors.gold : AppColors.bad))),
          Text('Duyulan: “$heard”',
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        ],
        if (!listening && r == null && heard.isEmpty)
          const Text('Mikrofona bas ve cümleyi oku. Kırmızı çıkan kelimeler anlaşılmayanlardır.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
        const Spacer(),
        Center(
          child: GestureDetector(
            onTap: _mic,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: listening ? 96 : 84,
              height: listening ? 96 : 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: listening ? AppColors.accent : AppColors.primary,
                boxShadow: [
                  BoxShadow(
                      color: (listening ? AppColors.accent : AppColors.primary).withValues(alpha: .4),
                      blurRadius: listening ? 24 : 8,
                      spreadRadius: listening ? 6 : 0),
                ],
              ),
              child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 44),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: ChunkyButton(label: 'Atla', outlined: true, onPressed: listening ? null : _next)),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ChunkyButton(label: 'Sonraki', onPressed: (listening || r == null) ? null : _next),
          ),
        ]),
      ]),
    );
  }
}
