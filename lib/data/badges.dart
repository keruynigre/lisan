import '../state/progress.dart';
import 'course.dart';

class Achievement {
  final String id;
  final String emoji;
  final String title;
  final String description;
  final bool Function(Progress p) earned;
  const Achievement(this.id, this.emoji, this.title, this.description, this.earned);
}

final badges = <Achievement>[
  Achievement('first_lesson', '🌱', 'İlk Adım', 'İlk dersini tamamla', (p) => p.lessonsDone >= 1),
  Achievement('lessons_25', '📚', 'Çalışkan', '25 ders tamamla', (p) => p.lessonsDone >= 25),
  Achievement('lessons_100', '🏛️', 'Bilge', '100 ders tamamla', (p) => p.lessonsDone >= 100),
  Achievement('perfect_5', '💎', 'Kusursuz', '5 dersi hatasız bitir', (p) => p.perfectLessons >= 5),
  Achievement('streak_3', '🔥', 'Isınıyor', '3 günlük seri yap', (p) => p.streak >= 3),
  Achievement('streak_7', '🔥', 'Bir Hafta', '7 günlük seri yap', (p) => p.streak >= 7),
  Achievement('streak_30', '🌋', 'Durdurulamaz', '30 günlük seri yap', (p) => p.streak >= 30),
  Achievement('xp_500', '⚡', 'Enerjik', '500 XP topla', (p) => p.totalXp >= 500),
  Achievement('xp_2000', '🌟', 'Yıldız', '2000 XP topla', (p) => p.totalXp >= 2000),
  Achievement('words_50', '🔤', 'Kelime Avcısı', '50 kelime öğren', (p) => p.learnedWordCount >= 50),
  Achievement('words_150', '📖', 'Sözlük', '150 kelime öğren', (p) => p.learnedWordCount >= 150),
  Achievement('exam_1', '🎓', 'Sınav Geçti', 'İlk ünite sınavını geç', (p) => p.examsPassed >= 1),
  Achievement('exam_10', '🏆', 'Yarı Yol', '10 ünite bitir', (p) => p.completedUnits >= 10),
  Achievement('course_done', '👑', 'Kursu Bitirdi', 'Tüm üniteleri bitir', (p) => p.completedUnits >= course.length),
  Achievement('cards_100', '🃏', 'Kart Ustası', '100 kelime kartı çalış', (p) => p.cardsReviewed >= 100),
  Achievement('talk_1', '💬', 'Sohbet Başladı', 'Emma ile bir senaryoyu bitir', (p) => p.scenariosDone >= 1),
  Achievement('talk_all', '🗣️', 'Konuşkan', '6 senaryo konuşması bitir', (p) => p.scenariosDone >= 6),
  Achievement('ai_chat', '✨', 'Yapay Zekâ Dostu', 'Serbest sohbette 10 mesaj yaz', (p) => p.aiChats >= 10),
  Achievement('pron_90', '🎙️', 'Net Telaffuz', 'Telaffuz pratiğinde %90 ortalama yap', (p) => p.bestPronunciation >= 90),
];
