import 'dart:async';

import 'package:flutter/material.dart';

import '../data/course.dart';
import '../logic/exercises.dart';
import 'common.dart';

/// Her alıştırma görünümü, kullanıcının o anki cevabını [onAnswer] ile bildirir.
/// `null` => henüz kontrol edilebilir bir cevap yok.
typedef AnswerCallback = void Function(String? answer);

class ExerciseView extends StatelessWidget {
  final Exercise ex;
  final AnswerCallback onAnswer;
  final bool locked; // kontrol edildikten sonra etkileşim kapalı
  const ExerciseView({super.key, required this.ex, required this.onAnswer, required this.locked});

  @override
  Widget build(BuildContext context) {
    final body = switch (ex.type) {
      ExType.choice => _ChoiceView(ex: ex, onAnswer: onAnswer, locked: locked),
      ExType.listenChoice => _ChoiceView(ex: ex, onAnswer: onAnswer, locked: locked),
      ExType.build => _BuildView(ex: ex, onAnswer: onAnswer, locked: locked),
      ExType.listenBuild => _BuildView(ex: ex, onAnswer: onAnswer, locked: locked),
      ExType.type => _TypeView(ex: ex, onAnswer: onAnswer, locked: locked),
      ExType.match => _MatchView(ex: ex, onAnswer: onAnswer),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (ex.isNew)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: .15), borderRadius: BorderRadius.circular(8)),
              child: const Text('✨ YENİ KELİME',
                  style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800, fontSize: 12)),
            ),
          ]),
        ),
      Text(ex.instruction, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 18),
      Expanded(child: body),
    ]);
  }
}

// ---------------- Seslendirme düğmeleri ----------------
class SpeakButtons extends StatelessWidget {
  final String text;
  final bool big;
  const SpeakButtons({super.key, required this.text, this.big = true});

  @override
  Widget build(BuildContext context) {
    final size = big ? 96.0 : 52.0;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      _round(Icons.volume_up_rounded, size, AppColors.primary, () => Speech.say(text)),
      const SizedBox(width: 14),
      _round(Icons.slow_motion_video_rounded, size * .62, AppColors.accent, () => Speech.say(text, slow: true)),
    ]);
  }

  Widget _round(IconData icon, double size, Color c, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(size * .28),
            boxShadow: [BoxShadow(color: c.withValues(alpha: .6), offset: const Offset(0, 4))],
          ),
          child: Icon(icon, color: Colors.white, size: size * .5),
        ),
      );
}

/// İngilizce cümlede kelimelere dokununca Türkçe ipucu gösterir.
class HintText extends StatelessWidget {
  final String text;
  final bool english;
  const HintText({super.key, required this.text, required this.english});

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.4);
    if (!english) return Text(text, style: style);
    final words = text.split(' ');
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: words.map((w) {
        final key = w.toLowerCase().replaceAll(RegExp(r"[.,!?]"), '');
        final hint = hintDictionary[key];
        final t = Text(w,
            style: style.copyWith(
              decoration: hint != null ? TextDecoration.underline : null,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: AppColors.muted,
            ));
        if (hint == null) return t;
        return Tooltip(
          message: hint,
          triggerMode: TooltipTriggerMode.tap,
          preferBelow: false,
          textStyle: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(8)),
          child: t,
        );
      }).toList(),
    );
  }
}

class _PromptBubble extends StatelessWidget {
  final Exercise ex;
  const _PromptBubble({required this.ex});

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: .12), shape: BoxShape.circle),
        child: const Text('🦊', style: TextStyle(fontSize: 30)),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line, width: 2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (ex.speak != null && ex.promptIsEnglish) ...[
              GestureDetector(
                onTap: () => Speech.say(ex.speak!),
                child: const Icon(Icons.volume_up_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: 8),
            ],
            Flexible(child: HintText(text: ex.prompt, english: ex.promptIsEnglish)),
          ]),
        ),
      ),
    ]);
  }
}

// ---------------- Çoktan seçmeli ----------------
class _ChoiceView extends StatefulWidget {
  final Exercise ex;
  final AnswerCallback onAnswer;
  final bool locked;
  const _ChoiceView({required this.ex, required this.onAnswer, required this.locked});
  @override
  State<_ChoiceView> createState() => _ChoiceViewState();
}

class _ChoiceViewState extends State<_ChoiceView> {
  int? selected;

  @override
  void initState() {
    super.initState();
    if (widget.ex.speak != null) {
      Future.delayed(const Duration(milliseconds: 350), () => Speech.say(widget.ex.speak!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.ex;
    final listen = ex.type == ExType.listenChoice;
    return ListView(children: [
      if (listen) const SizedBox(height: 10),
      if (listen) SpeakButtons(text: ex.speak!) else _PromptBubble(ex: ex),
      const SizedBox(height: 28),
      for (var i = 0; i < ex.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TileButton(
            onTap: widget.locked
                ? null
                : () {
                    setState(() => selected = i);
                    if (listen) Speech.say(ex.options[i]);
                    widget.onAnswer(ex.options[i]);
                  },
            border: selected == i ? AppColors.primary : AppColors.line,
            fill: selected == i ? AppColors.primary.withValues(alpha: .08) : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: selected == i ? AppColors.primary : AppColors.line, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${i + 1}',
                    style: TextStyle(
                        color: selected == i ? AppColors.primary : AppColors.muted, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(ex.options[i],
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: selected == i ? AppColors.primary : AppColors.ink)),
              ),
            ]),
          ),
        ),
    ]);
  }
}

// ---------------- Kelime bankası ile cümle kurma ----------------
class _BuildView extends StatefulWidget {
  final Exercise ex;
  final AnswerCallback onAnswer;
  final bool locked;
  const _BuildView({required this.ex, required this.onAnswer, required this.locked});
  @override
  State<_BuildView> createState() => _BuildViewState();
}

class _BuildViewState extends State<_BuildView> {
  final List<int> chosen = [];

  @override
  void initState() {
    super.initState();
    if (widget.ex.speak != null) {
      Future.delayed(const Duration(milliseconds: 350), () => Speech.say(widget.ex.speak!));
    }
  }

  void _emit() => widget.onAnswer(chosen.isEmpty ? null : chosen.map((i) => widget.ex.tokens[i]).join(' '));

  Widget _chip(int i, {required bool inAnswer}) {
    final t = widget.ex.tokens[i];
    return TileButton(
      onTap: widget.locked
          ? null
          : () {
              setState(() => inAnswer ? chosen.remove(i) : chosen.add(i));
              if (!inAnswer && widget.ex.answerIsEnglish) Speech.say(t);
              _emit();
            },
      child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.ex;
    return ListView(children: [
      if (ex.type == ExType.listenBuild) SpeakButtons(text: ex.speak!, big: false) else _PromptBubble(ex: ex),
      const SizedBox(height: 20),
      // Cevap alanı (çizgili satırlar)
      Container(
        constraints: const BoxConstraints(minHeight: 120),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.line, width: 2),
            bottom: BorderSide(color: AppColors.line, width: 2),
          ),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final i in chosen) _chip(i, inAnswer: true)],
        ),
      ),
      const SizedBox(height: 28),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 10,
        children: [
          for (var i = 0; i < ex.tokens.length; i++)
            chosen.contains(i)
                ? Opacity(
                    opacity: 0,
                    child: IgnorePointer(child: _chip(i, inAnswer: false)),
                  )
                : _chip(i, inAnswer: false),
        ],
      ),
    ]);
  }
}

// ---------------- Yazarak çeviri ----------------
class _TypeView extends StatefulWidget {
  final Exercise ex;
  final AnswerCallback onAnswer;
  final bool locked;
  const _TypeView({required this.ex, required this.onAnswer, required this.locked});
  @override
  State<_TypeView> createState() => _TypeViewState();
}

class _TypeViewState extends State<_TypeView> {
  final c = TextEditingController();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      _PromptBubble(ex: widget.ex),
      const SizedBox(height: 20),
      TextField(
        controller: c,
        enabled: !widget.locked,
        autofocus: true,
        minLines: 3,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(
          hintText: 'İngilizce yaz…',
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line, width: 2)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
        ),
        onChanged: (v) => widget.onAnswer(v.trim().isEmpty ? null : v),
      ),
    ]);
  }
}

// ---------------- Eşleştirme ----------------
class _MatchView extends StatefulWidget {
  final Exercise ex;
  final AnswerCallback onAnswer;
  const _MatchView({required this.ex, required this.onAnswer});
  @override
  State<_MatchView> createState() => _MatchViewState();
}

class _MatchViewState extends State<_MatchView> {
  late final List<String> left;
  late final List<String> right;
  final Set<String> done = {};
  String? selLeft;
  String? selRight;
  String? wrongLeft;
  String? wrongRight;
  int mistakes = 0;

  @override
  void initState() {
    super.initState();
    left = widget.ex.pairs.map((p) => p.$1).toList()..shuffle();
    right = widget.ex.pairs.map((p) => p.$2).toList()..shuffle();
  }

  void _tryMatch() {
    if (selLeft == null || selRight == null) return;
    final ok = widget.ex.pairs.any((p) => p.$1 == selLeft && p.$2 == selRight);
    if (ok) {
      feedbackHaptic(true);
      done.add(selLeft!);
      done.add('tr:${selRight!}');
      selLeft = selRight = null;
      if (done.length == widget.ex.pairs.length * 2) {
        widget.onAnswer('__match__');
      }
    } else {
      feedbackHaptic(false);
      mistakes++;
      wrongLeft = selLeft;
      wrongRight = selRight;
      selLeft = selRight = null;
      Timer(const Duration(milliseconds: 450), () {
        if (mounted) setState(() => wrongLeft = wrongRight = null);
      });
    }
  }

  Widget _tile(String text, {required bool isLeft}) {
    final key = isLeft ? text : 'tr:$text';
    final isDone = done.contains(key);
    final isSel = isLeft ? selLeft == text : selRight == text;
    final isWrong = isLeft ? wrongLeft == text : wrongRight == text;
    Color border = AppColors.line;
    Color fill = Colors.white;
    if (isSel) {
      border = AppColors.primary;
      fill = AppColors.primary.withValues(alpha: .08);
    }
    if (isWrong) {
      border = AppColors.bad;
      fill = AppColors.badBg;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedOpacity(
        opacity: isDone ? .35 : 1,
        duration: const Duration(milliseconds: 200),
        child: TileButton(
          border: isDone ? AppColors.good : border,
          fill: isDone ? AppColors.goodBg : fill,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          onTap: isDone
              ? null
              : () {
                  setState(() {
                    if (isLeft) {
                      selLeft = text;
                      Speech.say(text);
                    } else {
                      selRight = text;
                    }
                    _tryMatch();
                  });
                },
          child: Center(
            child: Text(text,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: [for (final t in left) _tile(t, isLeft: true)])),
        const SizedBox(width: 14),
        Expanded(child: Column(children: [for (final t in right) _tile(t, isLeft: false)])),
      ]),
    ]);
  }
}
