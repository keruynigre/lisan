import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/course.dart';
import '../data/scenarios.dart';
import '../state/progress.dart';
import 'exercises.dart';

/// Avatarın bir cevabı.
class BrainReply {
  final String en; // seslendirilecek İngilizce metin
  final String? tr; // Türkçe çeviri / açıklama
  final String? correction; // dilbilgisi düzeltmesi (Türkçe)
  final bool? ok; // kullanıcının cevabı kabul edildi mi (senaryo modunda)
  const BrainReply(this.en, {this.tr, this.correction, this.ok});
}

/// Avatarın "beyni": senaryo (çevrimdışı) veya yapay zekâ (çevrimiçi).
abstract class ChatBrain {
  String get title;
  bool get done;
  Future<BrainReply> start();
  Future<BrainReply> respond(String userText);

  /// Kullanıcı için örnek cevap (İngilizce, Türkçe); yoksa null.
  (String, String)? get hint => null;

  /// Senaryo modunda adımı atlar.
  BrainReply? skip() => null;
}

// =================== Senaryo ===================
class ScenarioBrain extends ChatBrain {
  final Scenario scenario;
  int step = 0;
  int fails = 0;
  int correct = 0;
  bool _done = false;
  ScenarioBrain(this.scenario);

  @override
  String get title => scenario.title;
  @override
  bool get done => _done;

  ScenarioStep get _cur => scenario.steps[step];

  @override
  Future<BrainReply> start() async => BrainReply(_cur.say, tr: _cur.sayTr);

  static bool matches(String answer, List<List<String>> expect) {
    final n = ' ${normalize(answer)} ';
    if (n.trim().isEmpty) return false;
    for (final group in expect) {
      if (!group.any((k) => n.contains(' ${normalize(k)} '))) return false;
    }
    return true;
  }

  BrainReply _advance({required bool ok}) {
    step++;
    fails = 0;
    if (step >= scenario.steps.length) {
      _done = true;
      return BrainReply('Great job! You finished the conversation.',
          tr: 'Harika iş! Konuşmayı tamamladın.', ok: ok);
    }
    return BrainReply(_cur.say, tr: _cur.sayTr, ok: ok);
  }

  @override
  Future<BrainReply> respond(String userText) async {
    if (_done) return const BrainReply('We are done. Well done!');
    if (matches(userText, _cur.expect)) {
      correct++;
      return _advance(ok: true);
    }
    fails++;
    return BrainReply(
      fails >= 2 ? 'Let me help you. You can say: ${_cur.suggestion}' : "Sorry, I didn't understand. Can you try again?",
      tr: fails >= 2
          ? 'Yardım edeyim. Şöyle diyebilirsin: "${_cur.suggestion}" (${_cur.suggestionTr})'
          : 'Anlayamadım, tekrar dener misin? (İpucu butonunu kullanabilirsin.)',
      ok: false,
    );
  }

  @override
  (String, String)? get hint => _done ? null : (_cur.suggestion, _cur.suggestionTr);

  @override
  BrainReply? skip() => _done ? null : _advance(ok: false);
}

// =================== Yapay zekâ (Claude API) ===================
class ApiError implements Exception {
  final String message;
  ApiError(this.message);
  @override
  String toString() => message;
}

class AiBrain extends ChatBrain {
  static const greeting = "Hi! I'm Emma. How are you today?";
  static const _endpoint = 'https://api.anthropic.com/v1/messages';
  static const model = 'claude-opus-5-5';

  final String topic;
  final String apiKey;
  // Asistan cevapları API'den geldiği gibi (düşünme blokları dahil) geri gönderilir.
  final List<Map<String, dynamic>> _messages = [];

  AiBrain({required this.topic, required this.apiKey});

  @override
  String get title => 'Serbest sohbet';
  @override
  bool get done => false;

  String get _system => tutorSystemPrompt(topic);

  @override
  Future<BrainReply> start() async => const BrainReply(greeting, tr: 'Merhaba! Ben Emma. Bugün nasılsın?');

  @override
  Future<BrainReply> respond(String userText) async {
    _messages.add({'role': 'user', 'content': userText});
    final http.Response res;
    try {
      res = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'content-type': 'application/json',
              'x-api-key': apiKey,
              'anthropic-version': '2026-10-21',
              'anthropic-beta': 'server-side-fallback-2026-07-01',
            },
            body: jsonEncode({
              'model': model,
              'max_tokens': 4000,
              'output_config': {'effort': 'low'},
              'fallbacks': 'default',
              'system': _system,
              'messages': _messages,
            }),
          )
          .timeout(const Duration(seconds: 60));
    } catch (e) {
      _messages.removeLast();
      throw ApiError('Bağlantı kurulamadı. İnternetini kontrol et.');
    }

    final body = utf8.decode(res.bodyBytes);
    if (res.statusCode != 200) {
      _messages.removeLast();
      String detail = '';
      try {
        detail = (jsonDecode(body)['error']?['message'] ?? '') as String;
      } catch (_) {}
      throw ApiError(switch (res.statusCode) {
        401 => 'API anahtarı geçersiz. Konuş sekmesindeki ⚙️ ile kontrol et.',
        403 => 'Bu API anahtarının yetkisi yok. ($detail)',
        429 => 'Çok fazla istek ya da kredi limiti. Biraz bekleyip tekrar dene.',
        529 || 503 => 'Servis şu an yoğun. Biraz sonra tekrar dene.',
        _ => 'Hata ${res.statusCode}: $detail',
      });
    }

    final data = jsonDecode(body) as Map<String, dynamic>;
    final content = List<dynamic>.from(data['content'] ?? const []);
    if (data['stop_reason'] == 'refusal') {
      _messages.removeLast();
      return const BrainReply("Let's talk about something else. What do you like to do on weekends?",
          tr: 'Başka bir konudan konuşalım. Hafta sonları ne yapmayı seversin?');
    }
    _messages.add({'role': 'assistant', 'content': content});

    final text = content
        .where((b) => b is Map && b['type'] == 'text')
        .map((b) => (b as Map)['text'] as String)
        .join('\n')
        .trim();
    return splitTutorReply(text);
  }
}

// =================== Ortak: öğretmen istemi ve cevap ayrıştırma ===================
const tutorGreeting = AiBrain.greeting;

String tutorSystemPrompt(String topic) {
  final learned = [
    for (final u in course)
      if (progress.lessonsCompleted(u.id) > 0) u.title
  ];
  return '''
You are Emma, a warm and patient English conversation partner inside a language-learning app.
The learner is a native Turkish speaker at roughly A1–A2 level${learned.isEmpty ? '' : ' who has studied these topics: ${learned.join(', ')}'}.

Talk with them in simple, natural English: short sentences and common words, 1–3 sentences per reply, and usually end with one easy question so the conversation keeps going. Your replies are read aloud by text-to-speech, so write plain spoken text with no lists, markdown or emoji.

If the learner's last message contains a grammar, spelling or word-choice mistake, add one final line after your English reply that starts with "TR:" and gives a short, friendly correction in Turkish, including the corrected English sentence. Leave that line out when there is no mistake. If the learner writes in Turkish, reply in English and use the TR: line to show how to say their message in English.

Conversation topic: $topic.
You have already greeted the learner with: "$tutorGreeting"''';
}

/// Model cevabını İngilizce kısım ve "TR:" düzeltmesi olarak ayırır.
BrainReply splitTutorReply(String raw) {
  // Bazı açık modeller (ör. Qwen) düşüncelerini <think> etiketiyle yazar: gizle.
  final text = raw.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').replaceAll('*', '').trim();
  final lines = text.split('\n');
  bool isTr(String l) => RegExp(r'^\s*TR\s*:', caseSensitive: false).hasMatch(l);
  final en = lines.where((l) => !isTr(l)).join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final tr = lines.where(isTr).map((l) => l.replaceFirst(RegExp(r'^\s*TR\s*:\s*', caseSensitive: false), ''));
  return BrainReply(en.isEmpty ? '...' : en, correction: tr.isEmpty ? null : tr.join('\n'));
}

// =================== Kendi modelin (OpenAI uyumlu sunucu) ===================
// Unsloth ile eğitilen modeller genelde Ollama, llama.cpp (llama-server), LM Studio veya
// vLLM ile sunulur. Hepsi /v1/chat/completions uç noktasını destekler.
class CustomModelBrain extends ChatBrain {
  final String topic;
  final String baseUrl;
  final String model;
  final String apiKey;
  final List<Map<String, String>> _messages = [];

  CustomModelBrain({required this.topic, required this.baseUrl, required this.model, this.apiKey = ''});

  @override
  String get title => 'Serbest sohbet ($model)';
  @override
  bool get done => false;

  /// "http://192.168.1.5:11434" -> "http://192.168.1.5:11434/v1"
  static String normalizeBase(String url) {
    var u = url.trim();
    if (u.isEmpty) return u;
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    for (final suffix in ['/chat/completions', '/completions']) {
      if (u.endsWith(suffix)) u = u.substring(0, u.length - suffix.length);
    }
    final uri = Uri.tryParse(u);
    if (uri != null && (uri.path.isEmpty || uri.path == '/')) u = '$u/v1';
    return u;
  }

  static Map<String, String> _headers(String key) => {
        'content-type': 'application/json',
        if (key.isNotEmpty) 'authorization': 'Bearer $key',
      };

  /// Sunucudaki modelleri listeler (bağlantı testi).
  static Future<List<String>> listModels(String baseUrl, String key) async {
    final http.Response res;
    try {
      res = await http
          .get(Uri.parse('${normalizeBase(baseUrl)}/models'), headers: _headers(key))
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      throw ApiError('Sunucuya ulaşılamadı. Adresi, portu ve telefonla bilgisayarın aynı Wi-Fi ağında olduğunu kontrol et.');
    }
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw ApiError('Sunucuya ulaşıldı ama API anahtarı eksik ya da hatalı (${res.statusCode}).');
    }
    if (res.statusCode != 200) throw ApiError('Sunucu hata döndürdü: ${res.statusCode}');
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    final list = (data is Map ? data['data'] ?? data['models'] : data) as List? ?? const [];
    return [
      for (final m in list)
        if (m is Map && (m['id'] ?? m['name']) != null) '${m['id'] ?? m['name']}'
    ];
  }

  @override
  Future<BrainReply> start() async =>
      const BrainReply(tutorGreeting, tr: 'Merhaba! Ben Emma. Bugün nasılsın?');

  @override
  Future<BrainReply> respond(String userText) async {
    _messages.add({'role': 'user', 'content': userText});
    final http.Response res;
    try {
      res = await http
          .post(
            Uri.parse('${normalizeBase(baseUrl)}/chat/completions'),
            headers: _headers(apiKey),
            body: jsonEncode({
              'model': model,
              'messages': [
                {'role': 'system', 'content': tutorSystemPrompt(topic)},
                {'role': 'assistant', 'content': tutorGreeting},
                ..._messages,
              ],
              'max_tokens': 4096,
              'temperature': 0.7,
              'stream': false,
            }),
          )
          .timeout(const Duration(seconds: 120));
    } catch (_) {
      _messages.removeLast();
      throw ApiError('Modele ulaşılamadı. Sunucunun açık olduğunu ve adresin doğru olduğunu kontrol et.');
    }
    final body = utf8.decode(res.bodyBytes);
    if (res.statusCode != 200) {
      _messages.removeLast();
      String detail = body.length > 160 ? body.substring(0, 160) : body;
      try {
        final e = jsonDecode(body)['error'];
        detail = (e is Map ? e['message'] : e)?.toString() ?? detail;
      } catch (_) {}
      throw ApiError(res.statusCode == 401 || res.statusCode == 403
          ? 'API anahtarı eksik ya da hatalı (${res.statusCode}). Ayarlardan kontrol et.'
          : res.statusCode == 404
          ? 'Model ya da adres bulunamadı (404). Model adını kontrol et: "$model"'
          : 'Sunucu hatası ${res.statusCode}: $detail');
    }
    final data = jsonDecode(body) as Map<String, dynamic>;
    final choice = (data['choices'] as List?)?.firstOrNull as Map?;
    final text = (choice?['message'] as Map?)?['content']?.toString() ?? '';
    if (splitTutorReply(text).en == '...') {
      _messages.removeLast();
      throw ApiError(choice?['finish_reason'] == 'length'
          ? 'Model cevabı yazmadan önce düşünmekle uğraştı ve sınıra takıldı. Daha küçük ya da düşünmesi kapalı bir model dene.'
          : 'Model boş cevap verdi. Tekrar dene.');
    }
    final reply = splitTutorReply(text);
    _messages.add({'role': 'assistant', 'content': text});
    return reply;
  }
}
