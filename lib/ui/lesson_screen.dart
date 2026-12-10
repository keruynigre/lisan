import 'package:flutter/material.dart';

import '../data/course.dart';
import '../logic/exercises.dart';
import '../state/progress.dart';
import 'common.dart';
import 'exercise_views.dart';

class LessonScreen extends StatefulWidget {
  final List<Exercise> exercises;
  final int? unitIndex;
  final int? lessonIndex;
  final bool practice;
  final bool exam;
  final String title;

  const LessonScreen({
    super.key,
    required this.exercises,
    required this.title,
    this.unitIndex,
    this.lessonIndex,
    this.practice = false,
    this.exam = false,
  });

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

enum _Phase { answering, correct, wrong }

class _LessonScreenState extends State<LessonScreen> {
  late final List<Exercise> queue = List.of(widget.exercises);
  late final int baseCount = widget.exercises.length;
  int pos = 0;
  int solved = 0; // ilerleme çubuğu
  int mistakes = 0;
  int combo = 0;
  String? answer;
  _Phase phase = _Phase.answering;
  bool typo = false;
  final started = DateTime.now();
  final Set<int> requeued = {};

  Exercise get ex => queue[pos];
  bool get hearts => !widget.practice && !widget.exam && !progress.unlimitedHearts;

  void _check() {
    if (answer == null) return;
    FocusScope.of(context).unfocus();
    bool ok;
    typo = false;
    if (ex.type == ExType.match) {
      ok = true;
    } else {
      final (c, t) = checkAnswer(answer!, ex.accepted);
      ok = c;
      typo = t;
    }
    feedbackHaptic(ok);
    for (final w in ex.wordKeys) {
      progress.recordWord(w, ok);
    }
    if (ex.sentenceKey != null) progress.recordSentence(ex.sentenceKey!, ok);

    setState(() {
      if (ok) {
        phase = _Phase.correct;
        solved++;
        combo++;
      } else {
        phase = _Phase.wrong;
        mistakes++;
        combo = 0;
        if (hearts) progress.loseHeart();
        // Yanlış yapılan soru sonda tekrar sorulur (bir kez).
        if (widget.exam) {
          solved++; // sınavda tekrar yok
        } else if (!requeued.contains(pos)) {
          requeued.add(queue.length);
          queue.add(ex);
        } else {
          solved++;
        }
      }
    });
    if (ok && ex.speak == null && ex.answerIsEnglish && ex.type != ExType.match) {
      Speech.say(ex.displayAnswer);
    }
  }

  void _next() {
    if (hearts && progress.currentHearts <= 0) {
      progress.flush();
      _outOfHearts();
      return;
    }
    if (pos + 1 >= queue.length) {
      _finish();
      return;
    }
    setState(() {
      pos++;
      answer = null;
      phase = _Phase.answering;
    });
  }

  void _finish() {
    if (widget.exam) {
      final score = (baseCount - mistakes) / baseCount;
      if (score < examPassRate) {
        progress.flush();
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => ExamFailScreen(score: score, unitIndex: widget.unitIndex!),
        ));
        return;
      }
    }
    final xp = progress.finishLesson(
      unitIndex: widget.unitIndex,
      lessonIndex: widget.lessonIndex,
      perfect: mistakes == 0,
      practice: widget.practice,
    );
    final accuracy = (100 * baseCount / (baseCount + mistakes)).round();
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => LessonDoneScreen(
        xp: xp,
        accuracy: accuracy,
        time: DateTime.now().difference(started),
        practice: widget.practice,
        exam: widget.exam,
      ),
    ));
  }

  void _outOfHearts() {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('💔', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 8),
          const Text('Canların bitti', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'Her ${Progress.heartRegenMinutes} dakikada 1 can yenilenir. Pratik yaparak da can kazanabilirsin.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 16),
          ),
          const SizedBox(height: 22),
          ChunkyButton(
            label: 'Tamam',
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
          ),
        ]),
      ),
    );
  }

  Future<bool> _confirmQuit() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dersten çıkılsın mı?'),
        content: const Text('Bu dersteki ilerlemen kaybolacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Devam et')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çık')),
        ],
      ),
    );
    if (r == true) progress.flush();
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    final total = baseCount + requeued.length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmQuit() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(children: [
            // Üst çubuk
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(children: [
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 28),
                  onPressed: () async {
                    if (await _confirmQuit() && context.mounted) Navigator.of(context).pop();
                  },
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: total == 0 ? 0 : solved / total),
                      duration: const Duration(milliseconds: 350),
                      builder: (_, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 16,
                        backgroundColor: AppColors.line,
                        color: combo >= 3 ? AppColors.accent : AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (widget.exam)
                  Text('📝 ${baseCount - mistakes}/$baseCount',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))
                else if (widget.practice)
                  const Text('🏋️', style: TextStyle(fontSize: 22))
                else
                  ListenableBuilder(
                    listenable: progress,
                    builder: (_, _) => Row(children: [
                      const Text('❤️', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 4),
                      Text(progress.unlimitedHearts ? '∞' : '${progress.currentHearts}',
                          style: const TextStyle(color: AppColors.bad, fontWeight: FontWeight.w800, fontSize: 17)),
                    ]),
                  ),
              ]),
            ),
            if (combo >= 3)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('🔥 $combo doğru üst üste!',
                    style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800)),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: ExerciseView(
                  key: ValueKey('ex$pos'),
                  ex: ex,
                  locked: phase != _Phase.answering,
                  onAnswer: (a) {
                    setState(() => answer = a);
                    if (ex.type == ExType.match && a != null) _check();
                  },
                ),
              ),
            ),
            _bottomBar(),
          ]),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    if (phase == _Phase.answering) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line, width: 2))),
        child: Row(children: [
          if (ex.type != ExType.match)
            Expanded(
              child: ChunkyButton(
                label: 'Atla',
                outlined: true,
                onPressed: () {
                  answer = '__skip__';
                  _check();
                },
              ),
            ),
          if (ex.type != ExType.match) const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ChunkyButton(label: 'Kontrol et', onPressed: answer == null ? null : _check),
          ),
        ]),
      );
    }
    final ok = phase == _Phase.correct;
    final praise = ['Harika!', 'Mükemmel!', 'Çok iyi!', 'Süper!', 'Aynen böyle!'];
    return Container(
      width: double.infinity,
      color: ok ? AppColors.goodBg : AppColors.badBg,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
              color: ok ? AppColors.good : AppColors.bad, size: 30),
          const SizedBox(width: 8),
          Text(ok ? praise[pos % praise.length] : 'Doğru cevap:',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: ok ? AppColors.goodDark : AppColors.badDark)),
        ]),
        if (!ok || typo || (ok && ex.accepted.length > 1 && ex.type != ExType.choice)) ...[
          const SizedBox(height: 6),
          if (typo)
            Text('Küçük bir yazım hatası var:',
                style: TextStyle(color: AppColors.goodDark.withValues(alpha: .9), fontSize: 15)),
          Row(children: [
            Expanded(
              child: Text(ex.type == ExType.match ? '' : ex.displayAnswer,
                  style: TextStyle(
                      fontSize: 17, color: ok ? AppColors.goodDark : AppColors.badDark, fontWeight: FontWeight.w600)),
            ),
            if (ex.answerIsEnglish)
              IconButton(
                icon: Icon(Icons.volume_up_rounded, color: ok ? AppColors.goodDark : AppColors.badDark),
                onPressed: () => Speech.say(ex.displayAnswer),
              ),
          ]),
        ],
        const SizedBox(height: 12),
        ChunkyButton(
          label: 'Devam',
          color: ok ? AppColors.good : AppColors.bad,
          shadow: ok ? AppColors.goodDark : AppColors.badDark,
          onPressed: _next,
        ),
      ]),
    );
  }
}

class LessonDoneScreen extends StatelessWidget {
  final int xp;
  final int accuracy;
  final Duration time;
  final bool practice;
  final bool exam;
  const LessonDoneScreen(
      {super.key,
      required this.xp,
      required this.accuracy,
      required this.time,
      required this.practice,
      this.exam = false});

  @override
  Widget build(BuildContext context) {
    final goalReached = progress.todayXp >= progress.dailyGoal;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.3, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Text(accuracy == 100 ? '🏆' : '🎉', style: const TextStyle(fontSize: 96)),
            ),
            const SizedBox(height: 16),
            Text(exam ? 'Sınavı geçtin! 🎓' : (practice ? 'Pratik tamamlandı!' : 'Ders tamamlandı!'),
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.primary)),
            if (practice)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('+1 can kazandın ❤️', style: TextStyle(color: AppColors.bad, fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 28),
            Row(children: [
              _stat('TOPLAM XP', '+$xp', AppColors.gold, '⚡'),
              const SizedBox(width: 10),
              _stat('DOĞRULUK', '%$accuracy', AppColors.good, '🎯'),
              const SizedBox(width: 10),
              _stat('SÜRE', formatDuration(time), AppColors.primary, '⏱️'),
            ]),
            const SizedBox(height: 20),
            if (goalReached)
              Text('Günlük hedefine ulaştın! 🔥 ${progress.displayStreak} günlük seri',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800, fontSize: 16)),
            const Spacer(),
            ChunkyButton(label: 'Devam', onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, Color c, String emoji) => Expanded(
        child: Container(
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.all(2),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11)),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Text('$emoji $value',
                  textAlign: TextAlign.center, style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 17)),
            ),
          ]),
        ),
      );
}

class ExamFailScreen extends StatelessWidget {
  final double score;
  final int unitIndex;
  const ExamFailScreen({super.key, required this.score, required this.unitIndex});

  @override
  Widget build(BuildContext context) {
    final pct = (score * 100).round();
    final need = (examPassRate * 100).round();
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            const Text('📝', style: TextStyle(fontSize: 90)),
            const SizedBox(height: 12),
            const Text('Bu sefer olmadı',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.badDark)),
            const SizedBox(height: 10),
            Text('Puanın: %$pct  •  Geçme notu: %$need',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            const Text(
              'Ünite tekrar dersini yapıp Pratik sekmesinde hatalarını çalıştıktan sonra tekrar dene. '
              'Sınavda can harcanmaz.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.4),
            ),
            const Spacer(),
            ChunkyButton(label: 'Tamam', onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
