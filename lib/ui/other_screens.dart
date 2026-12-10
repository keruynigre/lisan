import 'dart:math';

import 'package:flutter/material.dart';

import '../data/badges.dart';
import '../data/course.dart';
import '../logic/exercises.dart';
import '../state/progress.dart';
import 'common.dart';
import 'lesson_screen.dart';
import 'practice_modes.dart';
import 'reminders.dart';
import 'updater.dart';

// ======================= PRATİK =======================
class PracticeScreen extends StatelessWidget {
  const PracticeScreen({super.key});

  void _start(BuildContext context, {bool listening = false}) {
    final ex = LessonBuilder().buildPractice(progress, listeningOnly: listening);
    if (ex.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce Öğren sekmesinden birkaç ders tamamla.')),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => LessonScreen(exercises: ex, practice: true, title: 'Pratik'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: progress,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Pratik', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          const Text('Can kaybetmeden çalış. Her pratik +1 can kazandırır.',
              style: TextStyle(color: AppColors.muted, fontSize: 15)),
          const SizedBox(height: 20),
          _card(
            context,
            emoji: '🃏',
            title: 'Kelime kartları',
            subtitle: progress.dueCardCount > 0
                ? 'Bugün ${progress.dueCardCount} kartın tekrar zamanı geldi'
                : 'Bugünkü kartlar tamam 🎉 (ekstra çalışabilirsin)',
            color: AppColors.good,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FlashcardScreen())),
          ),
          _card(
            context,
            emoji: '🎙️',
            title: 'Telaffuz pratiği',
            subtitle: progress.bestPronunciation > 0
                ? 'Cümleleri sesli oku • En iyi ortalaman: %${progress.bestPronunciation}'
                : 'Cümleleri sesli oku, hangi kelimeleri doğru söylediğini gör',
            color: AppColors.bad,
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PronunciationScreen())),
          ),
          _card(
            context,
            emoji: '🧠',
            title: 'Akıllı tekrar',
            subtitle: progress.mistakeCount > 0
                ? '${progress.mistakeCount} zayıf nokta seni bekliyor'
                : 'Unutmaya başladığın kelimeleri tekrar et',
            color: AppColors.primary,
            onTap: () => _start(context),
          ),
          _card(
            context,
            emoji: '🎧',
            title: 'Dinleme pratiği',
            subtitle: 'Sadece kulak: duy ve oluştur',
            color: AppColors.accent,
            onTap: () => _start(context, listening: true),
          ),
          const SizedBox(height: 12),
          const Text('Nasıl çalışır?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text(
            'Her kelimenin bir "güç" puanı var (0-5). Doğru cevaplar gücü artırır, yanlışlar azaltır. '
            'Zaman geçtikçe güç azalır; güçlü kelimeler daha yavaş unutulur. Akıllı tekrar en zayıf kelimeleri '
            've yanlış yaptığın cümleleri seçer.',
            style: TextStyle(color: AppColors.muted, fontSize: 15, height: 1.4),
          ),
        ]),
      ),
    );
  }

  Widget _card(BuildContext context,
      {required String emoji,
      required String title,
      required String subtitle,
      required Color color,
      required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TileButton(
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(14)),
            child: Text(emoji, style: const TextStyle(fontSize: 28)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: AppColors.muted)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: color, size: 30),
        ]),
      ),
    );
  }
}

// ======================= KELİMELER =======================
class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});
  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return SafeArea(
      child: ListenableBuilder(
        listenable: progress,
        builder: (context, _) {
          final items = <(Unit, Word)>[
            for (final u in course)
              for (final w in u.words)
                if ((progress.words[w.en]?.seen ?? 0) > 0 &&
                    (query.isEmpty ||
                        w.en.toLowerCase().contains(query) ||
                        w.tr.toLowerCase().contains(query)))
                  (u, w)
          ];
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Kelimelerim (${progress.learnedWordCount})',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Ara…',
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.line, width: 2)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.line, width: 2)),
                  ),
                  onChanged: (v) => setState(() => query = v.toLowerCase().trim()),
                ),
              ]),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text('Henüz kelime yok. İlk dersini tamamla! 📚',
                            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 16)),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final (u, w) = items[i];
                        final st = progress.words[w.en]!;
                        final strength = st.effectiveStrength(now);
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.line, width: 2),
                          ),
                          child: Row(children: [
                            IconButton(
                              icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary),
                              onPressed: () => Speech.say(w.en),
                            ),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(w.en, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                                Text(w.tr, style: const TextStyle(color: AppColors.muted)),
                              ]),
                            ),
                            _StrengthBars(value: strength),
                            const SizedBox(width: 8),
                            Text(u.emoji, style: const TextStyle(fontSize: 18)),
                          ]),
                        );
                      },
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

class _StrengthBars extends StatelessWidget {
  final double value; // 0..5
  const _StrengthBars({required this.value});

  @override
  Widget build(BuildContext context) {
    final n = value.round().clamp(0, 5);
    final c = n >= 4 ? AppColors.good : (n >= 2 ? AppColors.gold : AppColors.bad);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(
        5,
        (i) => Container(
          margin: const EdgeInsets.only(left: 2),
          width: 5,
          height: 8.0 + i * 3,
          decoration: BoxDecoration(color: i < n ? c : AppColors.line, borderRadius: BorderRadius.circular(2)),
        ),
      ),
    );
  }
}

// ======================= PROFİL =======================
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: progress,
        builder: (context, _) {
          final days = progress.lastDays(7);
          final maxXp = max(progress.dailyGoal, days.map((e) => e.value).fold(0, max));
          const dayNames = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
          final completedUnits = course.where((u) => progress.lessonsCompleted(u.id) >= Unit.lessonCount).length;
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Profil', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.3,
              children: [
                _statBox('🔥', '${progress.displayStreak}', 'Günlük seri'),
                _statBox('⚡', '${progress.totalXp}', 'Toplam XP'),
                _statBox('📚', '${progress.learnedWordCount}', 'Kelime'),
                _statBox('🏅', '$completedUnits/${course.length}', 'Ünite'),
                _statBox('✅', '${progress.lessonsDone}', 'Ders'),
                _statBox('💎', '${progress.perfectLessons}', 'Hatasız ders'),
              ],
            ),
            const SizedBox(height: 12),
            // Seri dondurma
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE3F4FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFB5DEFA), width: 2),
              ),
              child: Row(children: [
                Text(progress.streakFreezes > 0 ? '🧊' * progress.streakFreezes : '🧊',
                    style: TextStyle(fontSize: 26, color: progress.streakFreezes > 0 ? null : Colors.grey)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Seri dondurma: ${progress.streakFreezes}/${Progress.maxFreezes}',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                      progress.streakProtected
                          ? 'Dün çalışmadın ama serin korunuyor! Bugün çalışırsan dondurma harcanır.'
                          : 'Bir gün çalışmazsan serin bozulmaz. Her 7 günlük seride 1 tane kazanırsın.',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 24),
            Text('Rozetler (${progress.earnedBadges.length}/${badges.length})',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: .78,
              children: [
                for (final b in badges)
                  _BadgeTile(badge: b, earned: progress.earnedBadges.contains(b.id)),
              ],
            ),
            const SizedBox(height: 24),
            const Text('Son 7 gün', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Container(
              height: 170,
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line, width: 2),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: days.map((e) {
                  final d = DateTime.parse(e.key);
                  final h = maxXp == 0 ? 0.0 : e.value / maxXp;
                  final reached = e.value >= progress.dailyGoal;
                  return Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text('${e.value}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                      const SizedBox(height: 4),
                      Container(
                        height: max(4, 100 * h),
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: reached ? AppColors.accent : AppColors.primary.withValues(alpha: .6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(dayNames[d.weekday - 1], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Ayarlar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            _settingsCard([
              ListTile(
                title: const Text('Günlük hedef'),
                subtitle: Text('${progress.dailyGoal} XP / gün'),
                trailing: DropdownButton<int>(
                  value: progress.dailyGoal,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 15, child: Text('Rahat (15)')),
                    DropdownMenuItem(value: 30, child: Text('Normal (30)')),
                    DropdownMenuItem(value: 50, child: Text('Ciddi (50)')),
                    DropdownMenuItem(value: 100, child: Text('Yoğun (100)')),
                  ],
                  onChanged: (v) => progress.setDailyGoal(v!),
                ),
              ),
              SwitchListTile(
                title: const Text('Günlük hatırlatma'),
                subtitle: Text(progress.reminderOn
                    ? 'Her gün ${progress.reminderHour.toString().padLeft(2, '0')}:${progress.reminderMinute.toString().padLeft(2, '0')} (o gün çalıştıysan gelmez)'
                    : 'Kapalı'),
                value: progress.reminderOn,
                onChanged: (v) async {
                  if (v && !await Reminders.requestPermission()) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Bildirim izni verilmedi. Telefon ayarlarından Lisan için bildirimleri aç.')));
                    }
                    return;
                  }
                  progress.setReminder(on: v);
                },
              ),
              if (progress.reminderOn)
                ListTile(
                  title: const Text('Hatırlatma saati'),
                  trailing: Text(
                    '${progress.reminderHour.toString().padLeft(2, '0')}:${progress.reminderMinute.toString().padLeft(2, '0')}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.primary),
                  ),
                  onTap: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: progress.reminderHour, minute: progress.reminderMinute),
                      helpText: 'Hatırlatma saati',
                    );
                    if (t != null) progress.setReminder(on: true, hour: t.hour, minute: t.minute);
                  },
                ),
              SwitchListTile(
                title: const Text('Sınırsız can'),
                subtitle: const Text('Hatalarda can kaybetme'),
                value: progress.unlimitedHearts,
                onChanged: progress.setUnlimitedHearts,
              ),
              SwitchListTile(
                title: const Text('Titreşim geri bildirimi'),
                value: progress.soundEffects,
                onChanged: progress.setSoundEffects,
              ),
              ListTile(
                title: const Text('Ses'),
                subtitle: const Text('Daha doğal bir ses seç'),
                trailing: const Icon(Icons.record_voice_over_rounded, color: AppColors.primary),
                onTap: () => showVoicePicker(context),
              ),
              ListTile(
                title: const Text('Konuşma hızı'),
                subtitle: Slider(
                  value: progress.speechRate,
                  min: 0.2,
                  max: 0.7,
                  divisions: 10,
                  label: progress.speechRate.toStringAsFixed(2),
                  onChanged: progress.setSpeechRate,
                  onChangeEnd: (_) => Speech.say('This is how I speak.'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            _settingsCard([
              ListTile(
                leading: const Icon(Icons.system_update_rounded, color: AppColors.primary),
                title: const Text('Güncellemeleri denetle'),
                subtitle: FutureBuilder<String>(
                  future: Updater.currentVersion(),
                  builder: (_, v) => Text('Yüklü sürüm: ${v.data ?? '...'}'),
                ),
                onTap: () => Updater.checkManually(context),
              ),
              ListTile(
                leading: const Icon(Icons.lock_open_rounded),
                title: const Text('Tüm üniteleri aç'),
                subtitle: const Text('İstediğin yerden başla'),
                onTap: () => _confirm(context, 'Tüm üniteler açılsın mı?', 'Tüm dersler tamamlanmış sayılır.',
                    progress.unlockAll),
              ),
              ListTile(
                leading: const Icon(Icons.restart_alt_rounded, color: AppColors.bad),
                title: const Text('İlerlemeyi sıfırla', style: TextStyle(color: AppColors.bad)),
                onTap: () => _confirm(context, 'İlerleme sıfırlansın mı?',
                    'XP, seri, kelimeler ve tamamlanan dersler silinir. Bu geri alınamaz.', progress.reset),
              ),
            ]),
            const SizedBox(height: 20),
            const Center(
              child: Text('Lisan • kişisel kullanım için', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ),
          ]);
        },
      ),
    );
  }

  Widget _statBox(String emoji, String value, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line, width: 2),
        ),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
              Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
          ),
        ]),
      );

  Widget _settingsCard(List<Widget> children) => Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.line, width: 2),
        ),
        child: Column(children: children),
      );

  void _confirm(BuildContext context, String title, String body, VoidCallback action) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              action();
            },
            child: const Text('Evet'),
          ),
        ],
      ),
    );
  }
}

// ======================= SES SEÇİCİ =======================
Future<void> showVoicePicker(BuildContext context) async {
  final voices = await Speech.englishVoices();
  if (!context.mounted) return;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .75,
      builder: (_, scroll) => ListenableBuilder(
        listenable: progress,
        builder: (_, _) => ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
          const Text('Ses seç', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text(
            'Dinlemek için bir sese dokun. "Yüksek kalite" ve "internet gerekir" yazan sesler genellikle en doğal olanlardır.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              '💡 Daha doğal sesler için: Telefon Ayarları > Erişilebilirlik (veya Sistem > Diller) > '
              'Metin okuma çıkışı > Tercih edilen motor: "Google\'ın Konuşma Hizmetleri". '
              'Ardından motor ayarlarından İngilizce (ABD/İngiltere) için yüksek kaliteli ses verilerini indir.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
          const SizedBox(height: 12),
          if (voices.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Cihazda İngilizce ses bulunamadı. Yukarıdaki adımlarla Google seslerini yükle.',
                  textAlign: TextAlign.center),
            ),
          for (final v in voices)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                    color: progress.voiceName == v.name ? AppColors.primary : AppColors.line, width: 2),
              ),
              child: ListTile(
                leading: Icon(
                  progress.voiceName == v.name ? Icons.check_circle_rounded : Icons.play_circle_outline_rounded,
                  color: AppColors.primary,
                ),
                title: Text(v.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(v.detail),
                onTap: () async {
                  await Speech.useVoice(v);
                  Speech.say('Hi! I am your English teacher. Nice to meet you.');
                },
              ),
            ),
        ]),
      ),
    ),
  );
}

class _BadgeTile extends StatelessWidget {
  final Achievement badge;
  final bool earned;
  const _BadgeTile({required this.badge, required this.earned});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${badge.title}: ${badge.description}',
      triggerMode: TooltipTriggerMode.tap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: earned ? AppColors.gold.withValues(alpha: .15) : AppColors.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: earned ? AppColors.gold : AppColors.line, width: 2),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Opacity(
            opacity: earned ? 1 : .3,
            child: Text(earned ? badge.emoji : '🔒', style: const TextStyle(fontSize: 28)),
          ),
          const SizedBox(height: 4),
          Text(badge.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: earned ? AppColors.ink : AppColors.muted)),
        ]),
      ),
    );
  }
}
