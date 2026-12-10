import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lisan/data/course.dart';
import 'package:lisan/data/grammar.dart';
import 'package:lisan/logic/conversation.dart';
import 'package:lisan/logic/pronunciation.dart';
import 'package:lisan/state/progress.dart';
import 'package:lisan/ui/updater.dart';

void main() {
  group('telaffuz puanı', () {
    test('tam doğru okuma %100', () {
      expect(scorePronunciation('I wake up at seven.', 'i wake up at seven').score, 100);
    });
    test('rakamlar kelime sayılır', () {
      expect(scorePronunciation('I wake up at seven.', 'I wake up at 7').score, 100);
    });
    test('eksik/yanlış kelimeler işaretlenir', () {
      final r = scorePronunciation('The book is on the table.', 'the look is on the table');
      expect(r.matched, [true, false, true, true, true, true]);
      expect(r.score, 83);
    });
    test('kısaltmalar açılır', () {
      expect(scorePronunciation("I'm fine, thank you.", 'I am fine thank you').score, 100);
    });
  });

  group('seri dondurma', () {
    String daysAgo(int n) => dayKey(DateTime.now().subtract(Duration(days: n)));

    test('kaçırılan gün dondurmayla korunur', () {
      final p = Progress()
        ..streak = 10
        ..lastActiveDay = daysAgo(3) // 2 gün kaçırıldı
        ..streakFreezes = 2;
      expect(p.displayStreak, 10);
      expect(p.streakProtected, isTrue);
      p.addActivityXp(5);
      expect(p.streak, 11);
      expect(p.streakFreezes, 0);
    });

    test('dondurma yetmezse seri sıfırlanır', () {
      final p = Progress()
        ..streak = 10
        ..lastActiveDay = daysAgo(4) // 3 gün kaçırıldı
        ..streakFreezes = 2;
      expect(p.displayStreak, 0);
      p.addActivityXp(5);
      expect(p.streak, 1);
    });

    test('7 günlük seride dondurma kazanılır', () {
      final p = Progress()
        ..streak = 6
        ..lastActiveDay = daysAgo(1);
      p.addActivityXp(5);
      expect(p.streak, 7);
      expect(p.streakFreezes, 1);
    });
  });

  group('kelime kartları', () {
    test('biliyorum = ileri tarih, bilmiyorum = kısa süre', () {
      final p = Progress();
      p.recordWord('apple', false); // yanlış: hemen tekrar
      expect(p.dueCardCount, 1);
      p.rateCard('apple', CardRating.good);
      expect(p.dueCardCount, 0);
      expect(p.words['apple']!.dueMs, greaterThan(DateTime.now().add(const Duration(hours: 20)).millisecondsSinceEpoch));
      p.rateCard('apple', CardRating.again);
      final due = p.words['apple']!.dueMs - DateTime.now().millisecondsSinceEpoch;
      expect(due, lessThanOrEqualTo(10 * 60 * 1000));
      expect(p.cardsReviewed, 2);
    });
  });

  test('ilk ders rozeti kazanılır', () {
    final p = Progress();
    p.finishLesson(unitIndex: 0, lessonIndex: 0, perfect: true, practice: false);
    expect(p.earnedBadges, contains('first_lesson'));
    expect(p.pendingBadges.map((b) => b.id), contains('first_lesson'));
  });

  test('her ünitenin gramer notu var', () {
    for (final u in course) {
      expect(grammarNotes[u.id], isNotEmpty, reason: u.id);
    }
  });

  group('kendi model bağlantısı', () {
    test('adres düzeltme', () {
      expect(CustomModelBrain.normalizeBase('192.168.1.5:11434'), 'http://192.168.1.5:11434/v1');
      expect(CustomModelBrain.normalizeBase('http://pc:8080/'), 'http://pc:8080/v1');
      expect(CustomModelBrain.normalizeBase('http://pc:1234/v1/chat/completions'), 'http://pc:1234/v1');
      expect(CustomModelBrain.normalizeBase('https://x.io/api/v1'), 'https://x.io/api/v1');
    });

    test('cevap ayrıştırma (<think> ve TR satırı)', () {
      final r = splitTutorReply('<think>hmm</think>I am fine, thanks! How about you?\nTR: "I is fine" değil "I am fine" demelisin.');
      expect(r.en, 'I am fine, thanks! How about you?');
      expect(r.correction, contains('I am fine'));
    });

    test('OpenAI uyumlu sunucuyla uçtan uca sohbet', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      Map<String, dynamic>? lastBody;
      server.listen((req) async {
        if (req.uri.path == '/v1/models') {
          req.response.write(jsonEncode({
            'data': [
              {'id': 'lisan-tutor'}
            ]
          }));
        } else if (req.uri.path == '/v1/chat/completions') {
          lastBody = jsonDecode(await utf8.decoder.bind(req).join());
          req.response.write(jsonEncode({
            'choices': [
              {
                'message': {'role': 'assistant', 'content': 'Great! What do you like to eat?\nTR: "I likes" değil "I like".'}
              }
            ]
          }));
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
      final base = 'http://127.0.0.1:${server.port}';

      expect(await CustomModelBrain.listModels(base, ''), ['lisan-tutor']);

      final brain = CustomModelBrain(topic: 'food', baseUrl: base, model: 'lisan-tutor');
      final r = await brain.respond('I likes pizza');
      expect(r.en, 'Great! What do you like to eat?');
      expect(r.correction, contains('I like'));
      expect(lastBody!['model'], 'lisan-tutor');
      final msgs = lastBody!['messages'] as List;
      expect(msgs.first['role'], 'system');
      expect(msgs.last['content'], 'I likes pizza');

      await brain.respond('I like it');
      expect((lastBody!['messages'] as List).where((m) => m['role'] == 'assistant').length, 2);

      final wrongModel = CustomModelBrain(topic: 'x', baseUrl: '$base/nope', model: 'm');
      await expectLater(wrongModel.respond('hi'), throwsA(isA<ApiError>()));
      await server.close(force: true);
    });
  });

  group('uzaktan güncelleme', () {
    test('sürüm karşılaştırma', () {
      expect(Updater.compareVersions('1.10.0', '1.9.2'), greaterThan(0));
      expect(Updater.compareVersions('v1.3.0', '1.3.0'), 0);
      expect(Updater.compareVersions('1.3', '1.3.1'), lessThan(0));
      expect(Updater.compareVersions('2.0.0+7', '1.99.0'), greaterThan(0));
    });
    test('GitHub sürümünden arm64 APK seçilir', () {
      final info = Updater.parseRelease({
        'tag_name': 'v1.4.0',
        'body': 'Yenilikler',
        'assets': [
          {'name': 'lisan-1.4.0-armeabi-v7a.apk', 'browser_download_url': 'u32', 'size': 1},
          {'name': 'lisan-1.4.0-arm64-v8a.apk', 'browser_download_url': 'u64', 'size': 18874368, 'digest': 'sha256:abc'},
        ],
      })!;
      expect(info.version, '1.4.0');
      expect(info.apkUrl, 'u64');
      expect(info.sha256, 'abc');
      expect(Updater.parseRelease({'tag_name': 'v1', 'assets': []}), isNull);
    });
  });
}
