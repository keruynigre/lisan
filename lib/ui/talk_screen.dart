import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/scenarios.dart';
import '../logic/conversation.dart';
import '../state/progress.dart';
import 'avatar.dart';
import 'common.dart';

// ======================= Konuş sekmesi =======================
class TalkScreen extends StatelessWidget {
  const TalkScreen({super.key});

  static const topics = [
    ('Serbest', 'anything the learner wants to talk about'),
    ('Günlük hayat', 'daily routine and free time'),
    ('Yemek', 'food, cooking and restaurants'),
    ('Seyahat', 'travel and holidays'),
    ('İş / Okul', 'work or school life'),
    ('Hobiler', 'hobbies, music, films and sports'),
  ];

  void _openAi(BuildContext context) async {
    if (!progress.aiConfigured) {
      final ok = await showApiKeyDialog(context);
      if (ok != true || !context.mounted || !progress.aiConfigured) return;
    }
    if (!context.mounted) return;
    final topic = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Ne hakkında konuşalım?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (tr, en) in topics)
              ActionChip(label: Text(tr), onPressed: () => Navigator.pop(ctx, en)),
          ]),
        ]),
      ),
    );
    if (topic == null || !context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChatScreen(
        brain: progress.aiProvider == 'custom'
            ? CustomModelBrain(
                topic: topic, baseUrl: progress.customBaseUrl, model: progress.customModel, apiKey: progress.customKey)
            : AiBrain(topic: topic, apiKey: progress.apiKey),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          const Expanded(child: Text('Konuş', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900))),
          IconButton(
            tooltip: 'Yapay zekâ ayarları',
            icon: const Icon(Icons.settings_rounded, color: AppColors.muted),
            onPressed: () => showApiKeyDialog(context),
          ),
        ]),
        const SizedBox(height: 8),
        Center(
          child: GestureDetector(
            onTap: () => Speech.say("Hi! I'm Emma. Let's practice English together!"),
            child: const AvatarFace(size: 170),
          ),
        ),
        const SizedBox(height: 10),
        const Text("Merhaba, ben Emma! 👋 Benimle konuşarak pratik yap. Bana dokunursan konuşurum.",
            textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: AppColors.muted)),
        const SizedBox(height: 22),
        TileButton(
          onTap: () => _openAi(context),
          padding: const EdgeInsets.all(16),
          border: AppColors.primary,
          fill: AppColors.primary.withValues(alpha: .06),
          child: const Row(children: [
            Text('✨', style: TextStyle(fontSize: 30)),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Serbest sohbet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text('Yapay zekâ ile istediğin konuda konuş, hataların Türkçe düzeltilsin (Claude veya kendi modelin)',
                    style: TextStyle(color: AppColors.muted)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 30),
          ]),
        ),
        const SizedBox(height: 22),
        const Text('Senaryolar (internetsiz)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.05,
          children: [
            for (final s in scenarios)
              TileButton(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChatScreen(brain: ScenarioBrain(s)),
                )),
                padding: const EdgeInsets.all(12),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(s.emoji, style: const TextStyle(fontSize: 34)),
                  const SizedBox(height: 6),
                  Text(s.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(s.subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
          ],
        ),
      ]),
    );
  }
}

Future<bool?> showApiKeyDialog(BuildContext context) =>
    Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AiSettingsScreen()));

/// Serbest sohbet için yapay zekâ sağlayıcı ayarları.
class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});
  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late String provider = progress.aiProvider;
  late final claudeKey = TextEditingController(text: progress.apiKey);
  late final url = TextEditingController(text: progress.customBaseUrl);
  late final model = TextEditingController(text: progress.customModel);
  late final customKey = TextEditingController(text: progress.customKey);
  List<String> found = [];
  String? testMsg;
  bool testing = false;

  @override
  void dispose() {
    for (final c in [claudeKey, url, model, customKey]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      testing = true;
      testMsg = null;
    });
    try {
      found = await CustomModelBrain.listModels(url.text, customKey.text);
      testMsg = found.isEmpty
          ? '✅ Sunucuya bağlanıldı ama model listesi boş.'
          : '✅ Bağlantı başarılı! ${found.length} model bulundu. Aşağıdan birini seç.';
      if (model.text.trim().isEmpty && found.isNotEmpty) model.text = found.first;
    } on ApiError catch (e) {
      testMsg = '❌ ${e.message}';
    } finally {
      if (mounted) setState(() => testing = false);
    }
  }

  void _save() {
    progress.setApiKey(claudeKey.text);
    progress.setAiSettings(
        provider: provider, baseUrl: CustomModelBrain.normalizeBase(url.text), model: model.text, key: customKey.text);
    Navigator.pop(context, progress.aiConfigured);
  }

  InputDecoration _dec(String label, {String? hint}) =>
      InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), isDense: true);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Serbest sohbet ayarları', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [TextButton(onPressed: _save, child: const Text('KAYDET'))],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'claude', label: Text('Claude'), icon: Icon(Icons.cloud_outlined)),
            ButtonSegment(value: 'custom', label: Text('Kendi modelim'), icon: Icon(Icons.computer_rounded)),
          ],
          selected: {provider},
          onSelectionChanged: (s) => setState(() => provider = s.first),
        ),
        const SizedBox(height: 18),
        if (provider == 'claude') ...[
          const Text(
            'Anthropic\'in Claude modelini kullanır. console.anthropic.com adresinden bir API anahtarı oluştur. '
            'Kullanım ücretlidir ve faturası o hesaba yansır. Anahtar yalnızca bu telefonda saklanır.',
            style: TextStyle(height: 1.4),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: claudeKey,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: _dec('Claude API anahtarı'),
          ),
        ] else ...[
          const Text(
            'Unsloth ile eğittiğin (veya indirdiğin) bir modeli kendi bilgisayarında çalıştırıp '
            'Emma\'yı ona bağlayabilirsin. OpenAI uyumlu API sunan her sunucu çalışır: '
            'Ollama, llama.cpp (llama-server), LM Studio, vLLM.',
            style: TextStyle(height: 1.4),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: _dec('Sunucu adresi', hint: 'http://192.168.1.10:11434/v1'),
          ),
          const SizedBox(height: 12),
          TextField(controller: model, autocorrect: false, decoration: _dec('Model adı', hint: 'ör. lisan-tutor')),
          const SizedBox(height: 12),
          TextField(
            controller: customKey,
            obscureText: true,
            autocorrect: false,
            decoration: _dec('API anahtarı (gerekmiyorsa boş bırak)'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: testing ? null : _test,
            icon: testing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.wifi_tethering_rounded),
            label: const Text('Bağlantıyı test et'),
          ),
          if (testMsg != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(testMsg!)),
          if (found.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final m in found)
                ChoiceChip(
                  label: Text(m),
                  selected: model.text == m,
                  onSelected: (_) => setState(() => model.text = m),
                ),
            ]),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12)),
            child: const Text(
              'Unsloth Studio kullanıyorsan:\n'
              '• Studio ayarlarından bir API anahtarı oluştur ve yukarıdaki anahtar alanına yapıştır.\n'
              '• Adres: http://BILGISAYAR_IP:8888/v1 (Tailscale ile: http://100.x.x.x:8888/v1)\n'
              '• Studio\'da sohbet için bir model yüklü olmalı.\n\n'
              'Diğer sunucular:\n'
              '1) Unsloth ile eğittiğin modeli GGUF olarak kaydet (model.save_pretrained_gguf).\n'
              '2) Ollama: "ollama create lisan-tutor -f Modelfile" ile ekle; ağdan erişim için '
              'OLLAMA_HOST=0.0.0.0 ile başlat. Adres: http://BILGISAYAR_IP:11434/v1\n'
              '   llama.cpp: "llama-server -m model.gguf --host 0.0.0.0 --port 8080". Adres: http://BILGISAYAR_IP:8080/v1\n'
              '   LM Studio: Developer > Start Server, "Serve on Local Network" açık. Adres: http://BILGISAYAR_IP:1234/v1\n'
              '3) Telefon ve bilgisayar aynı Wi-Fi ağında olmalı; Windows güvenlik duvarı portu engelliyorsa izin ver.',
              style: TextStyle(fontSize: 13, height: 1.45),
            ),
          ),
        ],
        const SizedBox(height: 24),
        ChunkyButton(label: 'Kaydet', onPressed: _save),
      ]),
    );
  }
}

// ======================= Sohbet ekranı =======================
class _Msg {
  final bool fromUser;
  final String text;
  final String? tr;
  final String? correction;
  final bool? ok;
  bool showTr = false;
  _Msg(this.fromUser, this.text, {this.tr, this.correction, this.ok});
}

class ChatScreen extends StatefulWidget {
  final ChatBrain brain;
  const ChatScreen({super.key, required this.brain});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final msgs = <_Msg>[];
  final input = TextEditingController();
  final scroll = ScrollController();
  final stt = SpeechToText();
  bool sttReady = false;
  bool listening = false;
  bool thinking = false;
  bool showHint = false;
  bool rewarded = false;

  @override
  void initState() {
    super.initState();
    widget.brain.start().then(_avatarSays);
  }

  @override
  void dispose() {
    stt.cancel();
    Speech.stop();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _avatarSays(BrainReply r) {
    if (!mounted) return;
    setState(() => msgs.add(_Msg(false, r.en, tr: r.tr, correction: r.correction, ok: r.ok)));
    Speech.say(r.en);
    _scrollDown();
    if (widget.brain.done && !rewarded) {
      rewarded = true;
      progress.finishScenario();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Konuşma tamamlandı! +10 XP')));
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent + 200,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send([String? text]) async {
    final t = (text ?? input.text).trim();
    if (t.isEmpty || thinking) return;
    input.clear();
    setState(() {
      msgs.add(_Msg(true, t));
      thinking = true;
      showHint = false;
    });
    _scrollDown();
    try {
      final r = await widget.brain.respond(t);
      if (widget.brain is! ScenarioBrain) progress.countAiChat();
      if (r.ok != null) feedbackHaptic(r.ok!);
      // Kullanıcı mesajını doğru/yanlış olarak işaretle
      if (r.ok != null && mounted) {
        final last = msgs.lastWhere((m) => m.fromUser);
        final i = msgs.indexOf(last);
        msgs[i] = _Msg(true, last.text, ok: r.ok);
      }
      _avatarSays(r);
    } on ApiError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        setState(() => msgs.removeLast());
        input.text = t;
      }
    } finally {
      if (mounted) setState(() => thinking = false);
    }
  }

  Future<void> _toggleMic() async {
    if (listening) {
      await stt.stop();
      setState(() => listening = false);
      return;
    }
    await Speech.stop();
    if (!sttReady) {
      sttReady = await stt.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) setState(() => listening = false);
        },
        onError: (e) {
          if (mounted) setState(() => listening = false);
        },
      );
      if (!sttReady) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Mikrofon kullanılamıyor. İzin verdiğinden ve Google uygulamasının yüklü olduğundan emin ol.')));
        }
        return;
      }
    }
    setState(() => listening = true);
    await stt.listen(
      onResult: (r) {
        if (!mounted) return;
        setState(() => input.text = r.recognizedWords);
        if (r.finalResult && r.recognizedWords.trim().isNotEmpty) {
          setState(() => listening = false);
          _send(r.recognizedWords);
        }
      },
      listenOptions: SpeechListenOptions(
        localeId: 'en_US',
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 3),
        listenFor: const Duration(seconds: 30),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hint = widget.brain.hint;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(widget.brain.title, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: GestureDetector(
            onTap: () {
              final last = msgs.lastWhere((m) => !m.fromUser, orElse: () => _Msg(false, ''));
              if (last.text.isNotEmpty) Speech.say(last.text);
            },
            child: AvatarFace(size: 120, listening: listening),
          ),
        ),
        const Divider(height: 1, color: AppColors.line, thickness: 2),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            itemCount: msgs.length + (thinking ? 1 : 0),
            itemBuilder: (_, i) {
              if (i == msgs.length) {
                return const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Emma yazıyor…', style: TextStyle(color: AppColors.muted)),
                  ),
                );
              }
              return _bubble(msgs[i]);
            },
          ),
        ),
        if (showHint && hint != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('💡 ${hint.$1}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text(hint.$2, style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
              IconButton(icon: const Icon(Icons.volume_up_rounded), onPressed: () => Speech.say(hint.$1)),
            ]),
          ),
        if (!widget.brain.done) _inputBar(hint != null),
        if (widget.brain.done)
          Padding(
            padding: const EdgeInsets.all(16),
            child: ChunkyButton(label: 'Bitir', onPressed: () => Navigator.of(context).pop()),
          ),
      ]),
    );
  }

  Widget _inputBar(bool hasHint) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line, width: 2))),
      child: SafeArea(
        top: false,
        child: Column(children: [
          if (hasHint)
            Row(children: [
              TextButton.icon(
                onPressed: () => setState(() => showHint = !showHint),
                icon: const Icon(Icons.lightbulb_outline_rounded),
                label: const Text('İpucu'),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  final r = widget.brain.skip();
                  if (r != null) {
                    setState(() => showHint = false);
                    _avatarSays(r);
                  }
                },
                child: const Text('Atla'),
              ),
            ]),
          Row(children: [
            Expanded(
              child: TextField(
                controller: input,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: listening ? 'Dinliyorum… İngilizce konuş' : 'İngilizce yaz ya da mikrofona bas',
                  filled: true,
                  fillColor: AppColors.bg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _toggleMic,
              child: CircleAvatar(
                radius: 26,
                backgroundColor: listening ? AppColors.accent : AppColors.primary,
                child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 28),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              icon: Icon(Icons.send_rounded, color: thinking ? AppColors.muted : AppColors.primary),
              onPressed: thinking ? null : () => _send(),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _bubble(_Msg m) {
    final user = m.fromUser;
    final color = user
        ? (m.ok == false ? AppColors.badBg : (m.ok == true ? AppColors.goodBg : AppColors.primary.withValues(alpha: .1)))
        : AppColors.bg;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
        child: GestureDetector(
          onTap: user || m.tr == null ? null : () => setState(() => m.showTr = !m.showTr),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(user ? 16 : 4),
                bottomRight: Radius.circular(user ? 4 : 16),
              ),
              border: Border.all(color: AppColors.line, width: 1.5),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(m.text, style: const TextStyle(fontSize: 16, height: 1.35))),
                if (!user)
                  GestureDetector(
                    onTap: () => Speech.say(m.text),
                    child: const Padding(
                      padding: EdgeInsets.only(left: 6),
                      child: Icon(Icons.volume_up_rounded, size: 20, color: AppColors.primary),
                    ),
                  ),
                if (user && m.ok != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(m.ok! ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        size: 18, color: m.ok! ? AppColors.good : AppColors.bad),
                  ),
              ]),
              if (!user && m.tr != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(m.showTr ? m.tr! : 'Çeviri için dokun',
                      style: TextStyle(
                          color: AppColors.muted, fontSize: 13, fontStyle: m.showTr ? null : FontStyle.italic)),
                ),
              if (m.correction != null)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('✏️ ${m.correction}', style: const TextStyle(fontSize: 14, height: 1.35)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
