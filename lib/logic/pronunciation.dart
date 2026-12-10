import 'exercises.dart';

const _numbers = {
  '0': 'zero', '1': 'one', '2': 'two', '3': 'three', '4': 'four', '5': 'five', '6': 'six', '7': 'seven',
  '8': 'eight', '9': 'nine', '10': 'ten', '11': 'eleven', '12': 'twelve', '20': 'twenty', '50': 'fifty',
};

List<String> _words(String s) =>
    normalize(s.replaceAll('-', ' ')).split(' ').where((w) => w.isNotEmpty).map((w) => _numbers[w] ?? w).toList();

/// Telaffuz sonucu: hedef cümlenin her kelimesi doğru duyuldu mu?
class PronResult {
  final List<String> targetWords; // gösterim için (normalize edilmiş)
  final List<bool> matched;
  const PronResult(this.targetWords, this.matched);

  int get score => targetWords.isEmpty ? 0 : (100 * matched.where((m) => m).length / targetWords.length).round();
}

/// Konuşma tanıma çıktısını hedef cümleyle karşılaştırır (en uzun ortak alt dizi).
PronResult scorePronunciation(String target, String heard) {
  final t = _words(target);
  final h = _words(heard);
  final dp = List.generate(t.length + 1, (_) => List<int>.filled(h.length + 1, 0));
  for (var i = t.length - 1; i >= 0; i--) {
    for (var j = h.length - 1; j >= 0; j--) {
      dp[i][j] = t[i] == h[j] ? dp[i + 1][j + 1] + 1 : (dp[i + 1][j] > dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final matched = List<bool>.filled(t.length, false);
  var i = 0, j = 0;
  while (i < t.length && j < h.length) {
    if (t[i] == h[j]) {
      matched[i] = true;
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return PronResult(t, matched);
}
