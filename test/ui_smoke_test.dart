import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisan/data/course.dart';
import 'package:lisan/data/scenarios.dart';
import 'package:lisan/logic/conversation.dart';
import 'package:lisan/logic/exercises.dart';
import 'package:lisan/main.dart';
import 'package:lisan/state/progress.dart';
import 'package:lisan/ui/lesson_screen.dart';
import 'package:lisan/ui/practice_modes.dart';
import 'package:lisan/ui/talk_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await progress.load();
  });

  Future<void> pumpPhone(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(w);
    await t.pump(const Duration(milliseconds: 500));
  }

  testWidgets('tüm sekmeler hatasız açılır', (t) async {
    await pumpPhone(t, const LisanApp());
    for (final label in ['Konuş', 'Pratik', 'Kelimeler', 'Profil', 'Öğren']) {
      await t.tap(find.text(label).last);
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('yeni ekranlar hatasız açılır', (t) async {
    progress.recordWord('apple', false);
    progress.recordWord('water', false);
    for (final w in <Widget>[
      const FlashcardScreen(),
      const PronunciationScreen(),
      const AiSettingsScreen(),
    ]) {
      await pumpPhone(t, MaterialApp(home: w));
      expect(t.takeException(), isNull, reason: w.runtimeType.toString());
    }
    // Kartı çevir ve değerlendir
    await pumpPhone(t, const MaterialApp(home: FlashcardScreen()));
    await t.tap(find.text('CEVABI GÖSTER'));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('BİLİYORUM'));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.takeException(), isNull);
    // Kendi model sekmesi
    await pumpPhone(t, const MaterialApp(home: AiSettingsScreen()));
    await t.tap(find.text('Kendi modelim'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Bağlantıyı test et'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('gramer notları açılır', (t) async {
    await pumpPhone(t, const LisanApp());
    await t.ensureVisible(find.text('📘 Notlar').first);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('📘 Notlar').first);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('to be'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('sınav ekranı açılır', (t) async {
    final ex = LessonBuilder(3).buildLesson(0, Unit.examIndex);
    await pumpPhone(
        t,
        MaterialApp(
            home: LessonScreen(exercises: ex, unitIndex: 0, lessonIndex: Unit.examIndex, exam: true, title: 'x')));
    expect(find.textContaining('📝'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('senaryo sohbeti yazarak ilerler', (t) async {
    await pumpPhone(t, MaterialApp(home: ChatScreen(brain: ScenarioBrain(scenarios[1]))));
    expect(find.textContaining('What would you like to drink'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'A tea, please');
    await t.tap(find.byIcon(Icons.send_rounded));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Small or large'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
