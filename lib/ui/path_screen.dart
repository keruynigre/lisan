import 'dart:math';

import 'package:flutter/material.dart';

import '../data/course.dart';
import '../data/grammar.dart';
import '../logic/exercises.dart';
import '../state/progress.dart';
import 'common.dart';
import 'lesson_screen.dart';

class TopStats extends StatelessWidget {
  const TopStats({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('🇬🇧 EN', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        StatChip(
          emoji: progress.streakProtected ? '🧊' : '🔥',
          value: '${progress.displayStreak}',
          color: progress.practicedToday ? AppColors.accent : AppColors.muted,
        ),
        StatChip(emoji: '⚡', value: '${progress.totalXp}', color: AppColors.gold),
        StatChip(
          emoji: '❤️',
          value: progress.unlimitedHearts ? '∞' : '${progress.currentHearts}',
          color: AppColors.bad,
          onTap: () => showHeartsInfo(context),
        ),
      ]),
    );
  }
}

void showHeartsInfo(BuildContext context) {
  final next = progress.nextHeartIn;
  showModalBottomSheet(
    context: context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('❤️' * max(progress.currentHearts, 0) + '🤍' * (Progress.maxHearts - progress.currentHearts),
            style: const TextStyle(fontSize: 30)),
        const SizedBox(height: 12),
        Text(
          progress.unlimitedHearts
              ? 'Sınırsız can açık (Profil > Ayarlar).'
              : next == null
                  ? 'Canların dolu!'
                  : 'Sonraki can ${formatDuration(next)} içinde.\nPratik yaparak hemen can kazanabilirsin.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: AppColors.muted),
        ),
      ]),
    ),
  );
}

Future<void> startLesson(BuildContext context, int unitIndex, int lessonIndex) async {
  final exam = lessonIndex == Unit.examIndex;
  if (!exam && !progress.canStartLesson) {
    showHeartsInfo(context);
    return;
  }
  final exercises = LessonBuilder().buildLesson(unitIndex, lessonIndex);
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => LessonScreen(
      exercises: exercises,
      unitIndex: unitIndex,
      lessonIndex: lessonIndex,
      exam: exam,
      title: course[unitIndex].title,
    ),
  ));
}

class PathScreen extends StatefulWidget {
  const PathScreen({super.key});
  @override
  State<PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends State<PathScreen> {
  final _currentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _currentKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .4, duration: const Duration(milliseconds: 400));
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(children: [
        const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 4), child: TopStats()),
        const Divider(height: 1, color: AppColors.line, thickness: 2),
        Expanded(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) {
              final current = progress.currentLesson;
              return ListView(
                padding: const EdgeInsets.only(bottom: 40),
                children: [
                  _dailyGoalCard(),
                  for (var u = 0; u < course.length; u++) ...[
                    _UnitHeader(index: u),
                    for (var l = 0; l < Unit.lessonCount; l++)
                      _LessonNode(
                        key: current == (u, l) ? _currentKey : null,
                        unitIndex: u,
                        lessonIndex: l,
                        isCurrent: current == (u, l),
                      ),
                  ],
                  if (current == null)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('🎓 Tüm kursu bitirdin! Pratik sekmesinden tekrar yapmaya devam et.',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ),
                ],
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _dailyGoalCard() {
    final pct = (progress.todayXp / progress.dailyGoal).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line, width: 2),
      ),
      child: Row(children: [
        const Text('🎯', style: TextStyle(fontSize: 28)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Günlük hedef: ${progress.todayXp} / ${progress.dailyGoal} XP',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 10,
                backgroundColor: AppColors.line,
                color: pct >= 1 ? AppColors.accent : AppColors.gold,
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _UnitHeader extends StatelessWidget {
  final int index;
  const _UnitHeader({required this.index});

  @override
  Widget build(BuildContext context) {
    final u = course[index];
    final unlocked = progress.unitUnlocked(index);
    final done = progress.lessonsCompleted(u.id);
    final c = unlocked ? u.color : const Color(0xFFB9B6CC);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Color.lerp(c, Colors.black, .25)!, offset: const Offset(0, 4))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ÜNİTE ${index + 1}  •  $done/${Unit.lessonCount}',
                style: TextStyle(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w800, fontSize: 12)),
            const SizedBox(height: 4),
            Text(u.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 21)),
            const SizedBox(height: 2),
            Text(u.description, style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 14)),
          ]),
        ),
        Column(children: [
          Text(unlocked ? u.emoji : '🔒', style: const TextStyle(fontSize: 36)),
          if (grammarNotes.containsKey(u.id))
            GestureDetector(
              onTap: () => showGrammar(context, index),
              child: Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .25),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: .6), width: 1.5),
                ),
                child: const Text('📘 Notlar',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _LessonNode extends StatefulWidget {
  final int unitIndex;
  final int lessonIndex;
  final bool isCurrent;
  const _LessonNode({super.key, required this.unitIndex, required this.lessonIndex, required this.isCurrent});
  @override
  State<_LessonNode> createState() => _LessonNodeState();
}

class _LessonNodeState extends State<_LessonNode> with SingleTickerProviderStateMixin {
  late final AnimationController pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = course[widget.unitIndex];
    final done = progress.lessonsCompleted(u.id) > widget.lessonIndex;
    final unlocked = progress.lessonUnlocked(widget.unitIndex, widget.lessonIndex);
    final isExam = widget.lessonIndex == Unit.examIndex;
    final isReview = widget.lessonIndex == Unit.examIndex - 1;
    // zikzak yol
    final offset = sin((widget.unitIndex * Unit.lessonCount + widget.lessonIndex) * 1.1) * 80;

    final color = done ? AppColors.gold : (unlocked ? u.color : const Color(0xFFDCD9E8));
    final icon = done
        ? Icons.check_rounded
        : isExam
            ? Icons.emoji_events_rounded
            : isReview
            ? Icons.replay_rounded
            : unlocked
                ? Icons.star_rounded
                : Icons.lock_rounded;

    Widget node = GestureDetector(
      onTap: () => _showSheet(context, unlocked, done),
      child: Container(
        width: 76,
        height: 70,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color.lerp(color, Colors.black, .25)!, offset: const Offset(0, 6))],
        ),
        child: Icon(icon, color: unlocked || done ? Colors.white : const Color(0xFFAFABC4), size: 38),
      ),
    );

    if (widget.isCurrent) {
      node = Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: pulse,
          builder: (_, child) => Transform.translate(offset: Offset(0, -4 * pulse.value), child: child),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.line, width: 2),
            ),
            child: Text('BAŞLA', style: TextStyle(color: u.color, fontWeight: FontWeight.w900)),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: u.color.withValues(alpha: .35), width: 6)),
          child: node,
        ),
      ]);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Transform.translate(offset: Offset(offset, 0), child: Center(child: node)),
    );
  }

  void _showSheet(BuildContext context, bool unlocked, bool done) {
    final u = course[widget.unitIndex];
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${u.emoji}  ${u.title}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Ders ${widget.lessonIndex + 1}: ${lessonNames[widget.lessonIndex]}',
              style: const TextStyle(fontSize: 16, color: AppColors.muted)),
          if (widget.lessonIndex == Unit.examIndex)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '15 soru • Geçmek için %${(examPassRate * 100).round()} doğru gerekir • Can harcanmaz • '
                'Geçince sonraki ünite açılır.',
                style: const TextStyle(fontSize: 14, color: AppColors.ink, height: 1.4),
              ),
            ),
          const SizedBox(height: 20),
          if (unlocked)
            ChunkyButton(
              label: done ? 'Tekrar et (+XP)' : 'Başla',
              color: u.color,
              shadow: Color.lerp(u.color, Colors.black, .25)!,
              onPressed: () {
                Navigator.pop(ctx);
                startLesson(context, widget.unitIndex, widget.lessonIndex);
              },
            )
          else
            const Text('🔒 Önceki dersleri tamamlayınca açılır.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: AppColors.muted)),
        ]),
      ),
    );
  }
}

/// Ünitenin gramer notlarını gösterir.
void showGrammar(BuildContext context, int unitIndex) {
  final u = course[unitIndex];
  final notes = grammarNotes[u.id] ?? const [];
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .8,
      maxChildSize: .95,
      builder: (_, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        Text('📘 ${u.title}: Notlar', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        const Text('Örneklere dokunarak dinleyebilirsin.', style: TextStyle(color: AppColors.muted)),
        for (final n in notes) ...[
          const SizedBox(height: 18),
          Text(n.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: u.color)),
          const SizedBox(height: 6),
          Text(n.body, style: const TextStyle(fontSize: 15, height: 1.45)),
          const SizedBox(height: 8),
          for (final (en, tr) in n.examples)
            InkWell(
              onTap: () => Speech.say(en),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: u.color.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  Icon(Icons.volume_up_rounded, size: 20, color: u.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(en, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(tr, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                    ]),
                  ),
                ]),
              ),
            ),
        ],
      ]),
    ),
  );
}
