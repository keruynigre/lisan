import 'package:flutter_test/flutter_test.dart';
import 'package:lisan/data/course.dart';
import 'package:lisan/data/scenarios.dart';
import 'package:lisan/logic/conversation.dart';
import 'package:lisan/logic/exercises.dart';

void main() {
  test('her ünite ve ders için alıştırma üretilir', () {
    for (var seed = 0; seed < 20; seed++) {
      final b = LessonBuilder(seed);
      for (var u = 0; u < course.length; u++) {
        for (var l = 0; l < Unit.lessonCount; l++) {
          final ex = b.buildLesson(u, l);
          expect(ex.length, greaterThanOrEqualTo(8));
          for (final e in ex) {
            if (e.type == ExType.choice || e.type == ExType.listenChoice) {
              expect(e.options.toSet().length, e.options.length, reason: 'tekrarlı seçenek: ${e.options}');
              expect(e.options, contains(e.accepted.first));
            }
            if (e.type == ExType.build || e.type == ExType.listenBuild) {
              // Kelime bankasındaki doğru kelimelerle cevap kurulabilmeli
              final bank = e.tokens.map((t) => t.toLowerCase()).toList();
              for (final t in tokenize(e.accepted.first)) {
                expect(bank.remove(t.toLowerCase()), isTrue, reason: '"$t" bankada yok: ${e.accepted.first}');
              }
            }
          }
        }
      }
    }
  });

  test('ünite verisi tutarlı', () {
    expect(course.length, 20);
    expect(course.map((u) => u.id).toSet().length, course.length);
    for (final u in course) {
      expect(u.words.length, 12, reason: u.id);
      expect(u.sentences.length, 8, reason: u.id);
      expect(u.words.map((w) => w.en).toSet().length, 12, reason: '${u.id}: tekrarlı İngilizce kelime');
      expect(u.words.map((w) => w.tr).toSet().length, 12, reason: '${u.id}: tekrarlı Türkçe kelime');
    }
  });

  test('sınav 15 soru, eşleştirme yok', () {
    final b = LessonBuilder(1);
    for (var u = 0; u < course.length; u++) {
      final ex = b.buildLesson(u, Unit.examIndex);
      expect(ex.length, 15);
      expect(ex.where((e) => e.type == ExType.match), isEmpty);
    }
  });

  test('senaryo örnek cevapları kabul edilir, alakasız cevap reddedilir', () {
    for (final s in scenarios) {
      for (final st in s.steps) {
        expect(ScenarioBrain.matches(st.suggestion, st.expect), isTrue, reason: '${s.id}: ${st.suggestion}');
        if (st.expect.isNotEmpty) {
          expect(ScenarioBrain.matches('purple elephant', st.expect), isFalse, reason: '${s.id}: ${st.say}');
        }
      }
    }
  });

  test('senaryo akışı sona ulaşır', () async {
    final brain = ScenarioBrain(scenarios.first);
    await brain.start();
    for (final st in scenarios.first.steps) {
      final r = await brain.respond(st.suggestion);
      expect(r.ok, isTrue);
    }
    expect(brain.done, isTrue);
  });

  test('cevap karşılaştırma', () {
    expect(checkAnswer("I'm fine, thank you", ['I am fine, thank you.']).$1, isTrue);
    expect(checkAnswer('the book is on the tabel', ['The book is on the table.']), (true, true));
    expect(checkAnswer('the book is on the chair', ['The book is on the table.']).$1, isFalse);
    expect(checkAnswer('', ['hello']).$1, isFalse);
    expect(checkAnswer('Merhaba benim adım Ali', ['Merhaba, benim adım Ali.']).$1, isTrue);
  });
}
