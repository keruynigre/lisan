// Avatar ile çevrimdışı konuşma senaryoları.
// Her adımda avatar bir şey söyler; cevabın `expect` gruplarının her birinden
// en az bir anahtar kelime içermesi gerekir. `expect` boşsa her cevap kabul edilir.

class ScenarioStep {
  final String say;
  final String sayTr;
  final List<List<String>> expect;
  final String suggestion;
  final String suggestionTr;
  const ScenarioStep(this.say, this.sayTr, this.expect, this.suggestion, this.suggestionTr);
}

class Scenario {
  final String id;
  final String title;
  final String subtitle;
  final String emoji;
  final List<ScenarioStep> steps;
  const Scenario(this.id, this.title, this.subtitle, this.emoji, this.steps);
}

const _thanks = ['thank', 'thanks', 'bye', 'goodbye', 'you too', 'see you'];

const scenarios = <Scenario>[
  Scenario('meet', 'Tanışma', 'Kendini tanıt, sohbet başlat', '👋', [
    ScenarioStep("Hi! I'm Emma. What's your name?", 'Merhaba! Ben Emma. Adın ne?', [],
        'My name is Ali.', 'Benim adım Ali.'),
    ScenarioStep('Nice to meet you! How are you today?', 'Tanıştığıma memnun oldum! Bugün nasılsın?', [
      ['fine', 'good', 'great', 'okay', 'ok', 'well', 'tired', 'not bad', 'happy', 'bad', 'so so']
    ], 'I am fine, thank you. And you?', 'İyiyim, teşekkürler. Ya sen?'),
    ScenarioStep("I'm great, thanks! Where are you from?", 'Harikayım, teşekkürler! Nerelisin?', [
      ['from', 'turkey', 'turkish', 'istanbul', 'ankara', 'izmir', 'live']
    ], 'I am from Turkey.', "Türkiye'denim."),
    ScenarioStep('Cool! What do you do?', 'Güzel! Ne iş yapıyorsun?', [], 'I am a student.', 'Ben öğrenciyim.'),
    ScenarioStep('Why are you learning English?', 'Neden İngilizce öğreniyorsun?', [],
        'I want to travel the world.', 'Dünyayı gezmek istiyorum.'),
    ScenarioStep("That's great! It was nice talking to you. Goodbye!",
        'Harika! Seninle konuşmak güzeldi. Hoşça kal!', [
      ['thank', 'thanks', 'bye', 'goodbye', 'you too', 'see you', 'nice']
    ], 'Goodbye! See you later.',
        'Hoşça kal! Sonra görüşürüz.'),
  ]),
  Scenario('cafe', 'Kafede', 'İçecek ve yiyecek sipariş et', '☕', [
    ScenarioStep('Hello! What would you like to drink?', 'Merhaba! Ne içmek istersiniz?', [
      ['coffee', 'tea', 'water', 'juice', 'milk', 'latte', 'cola', 'lemonade', 'cappuccino', 'americano']
    ], 'I would like a coffee, please.', 'Bir kahve istiyorum, lütfen.'),
    ScenarioStep('Sure. Small or large?', 'Tabii. Küçük mü büyük mü?', [
      ['small', 'large', 'big', 'medium']
    ], 'Large, please.', 'Büyük, lütfen.'),
    ScenarioStep('Anything to eat?', 'Yiyecek bir şey ister misiniz?', [
      ['yes', 'no', 'cake', 'sandwich', 'cookie', 'nothing', 'croissant', 'muffin', 'please', 'thanks']
    ], 'Yes, a piece of cake, please.', 'Evet, bir dilim kek lütfen.'),
    ScenarioStep('For here or to go?', 'Burada mı, yanınıza mı?', [
      ['here', 'go', 'take away', 'takeaway']
    ], 'For here, please.', 'Burada, lütfen.'),
    ScenarioStep("That's eight dollars. Cash or card?", 'Sekiz dolar. Nakit mi kart mı?', [
      ['cash', 'card']
    ], 'Card, please.', 'Kart, lütfen.'),
    ScenarioStep('Here you go. Have a nice day!', 'Buyurun. İyi günler!', [_thanks],
        'Thank you, you too!', 'Teşekkürler, size de!'),
  ]),
  Scenario('directions', 'Yol Sorma', 'Şehirde bir yeri bul', '🗺️', [
    ScenarioStep('Hi, you look lost. Can I help you?', 'Merhaba, kaybolmuş gibisin. Yardım edebilir miyim?', [
      ['where', 'station', 'museum', 'looking', 'find', 'how', 'hotel', 'hospital', 'way']
    ], 'Yes, where is the train station?', 'Evet, tren istasyonu nerede?'),
    ScenarioStep('Go straight and turn left at the bank. Do you understand?',
        'Düz git ve bankadan sola dön. Anladın mı?', [
      ['yes', 'understand', 'ok', 'okay', 'sorry', 'again', 'no', 'far']
    ], 'Yes, I understand. Is it far?', 'Evet, anladım. Uzak mı?'),
    ScenarioStep("No, it's near. Do you want to walk or take the bus?",
        'Hayır, yakın. Yürümek mi istersin, otobüse binmek mi?', [
      ['walk', 'bus', 'foot', 'taxi']
    ], 'I want to walk.', 'Yürümek istiyorum.'),
    ScenarioStep('Good idea, the weather is nice. Anything else?', 'İyi fikir, hava güzel. Başka bir şey?', [
      ['no', 'thank', 'thanks', 'yes']
    ], 'No, thank you very much!', 'Hayır, çok teşekkür ederim!'),
    ScenarioStep("You're welcome. Have a good trip!", 'Rica ederim. İyi yolculuklar!', [_thanks],
        'Thanks, bye!', 'Teşekkürler, hoşça kal!'),
  ]),
  Scenario('hotel', 'Otelde', 'Otele giriş yap', '🏨', [
    ScenarioStep('Good evening! Welcome to the Sun Hotel. Do you have a reservation?',
        "İyi akşamlar! Sun Otel'e hoş geldiniz. Rezervasyonunuz var mı?", [
      ['yes', 'no', 'reservation', 'booked', 'book']
    ], 'Yes, I have a reservation.', 'Evet, rezervasyonum var.'),
    ScenarioStep('What is your name, please?', 'Adınız nedir, lütfen?', [], 'My name is Ali Yilmaz.',
        'Adım Ali Yılmaz.'),
    ScenarioStep('Thank you. How many nights will you stay?', 'Teşekkürler. Kaç gece kalacaksınız?', [
      ['one', 'two', 'three', 'four', 'five', 'six', 'seven', 'night', 'nights', 'week', '1', '2', '3', '4', '5']
    ], 'Three nights, please.', 'Üç gece, lütfen.'),
    ScenarioStep('Would you like breakfast?', 'Kahvaltı ister misiniz?', [
      ['yes', 'no', 'please', 'thanks', 'thank']
    ], 'Yes, please.', 'Evet, lütfen.'),
    ScenarioStep('Your room is 204, on the second floor. Do you need help with your bags?',
        'Odanız 204, ikinci katta. Çantalarınız için yardım ister misiniz?', [
      ['yes', 'no', 'thank', 'thanks', 'please', 'fine']
    ], "No, thank you. I'm fine.", 'Hayır, teşekkürler. Gerek yok.'),
    ScenarioStep('Enjoy your stay!', 'İyi konaklamalar!', [_thanks], 'Thank you!', 'Teşekkür ederim!'),
  ]),
  Scenario('doctor', 'Doktorda', 'Şikayetini anlat', '🩺', [
    ScenarioStep("Hello, what's the problem today?", 'Merhaba, bugün sorun nedir?', [
      ['headache', 'pain', 'sick', 'hurts', 'hurt', 'fever', 'cold', 'stomach', 'ill', 'cough', 'feel', 'ache']
    ], 'I have a headache.', 'Başım ağrıyor.'),
    ScenarioStep('I see. When did it start?', 'Anlıyorum. Ne zaman başladı?', [
      ['day', 'days', 'week', 'yesterday', 'morning', 'since', 'hours', 'ago', 'today', 'night']
    ], 'It started yesterday.', 'Dün başladı.'),
    ScenarioStep('Do you have a fever?', 'Ateşin var mı?', [
      ['yes', 'no', 'little', 'bit', 'not', 'do not']
    ], "No, I don't.", 'Hayır, yok.'),
    ScenarioStep('OK. Take this medicine twice a day and drink lots of water. Any questions?',
        'Tamam. Bu ilacı günde iki kez al ve bol su iç. Sorun var mı?', [
      ['no', 'yes', 'when', 'how', 'thank', 'thanks', 'can']
    ], 'No. Thank you, doctor.', 'Hayır. Teşekkürler, doktor.'),
    ScenarioStep('Get well soon!', 'Geçmiş olsun!', [_thanks], 'Thank you, goodbye!', 'Teşekkürler, hoşça kalın!'),
  ]),
  Scenario('shop', 'Alışverişte', 'Kıyafet satın al', '🛍️', [
    ScenarioStep('Hi! Can I help you?', 'Merhaba! Yardımcı olabilir miyim?', [
      ['looking', 'want', 'need', 'buy', 'shirt', 'shoes', 'jacket', 'dress', 'yes', 'just']
    ], 'Yes, I am looking for a jacket.', 'Evet, bir ceket arıyorum.'),
    ScenarioStep('What size are you?', 'Bedeniniz ne?', [
      ['small', 'medium', 'large', 'size', 's', 'm', 'l', 'xl', 'do not know', 'not sure']
    ], 'Medium, please.', 'Orta (M), lütfen.'),
    ScenarioStep('What color do you like?', 'Hangi rengi seversiniz?', [
      ['black', 'white', 'blue', 'red', 'green', 'grey', 'gray', 'brown', 'yellow', 'pink', 'any']
    ], 'I like black.', 'Siyahı severim.'),
    ScenarioStep('Here it is. Do you want to try it on?', 'İşte burada. Denemek ister misiniz?', [
      ['yes', 'no', 'please', 'sure', 'ok', 'okay']
    ], 'Yes, please.', 'Evet, lütfen.'),
    ScenarioStep("It looks great on you! It's fifty dollars.", 'Size çok yakıştı! Elli dolar.', [
      ['take', 'buy', 'expensive', 'cheaper', 'discount', 'ok', 'okay', 'card', 'cash', 'good', 'great']
    ], "Great, I'll take it.", 'Harika, alıyorum.'),
    ScenarioStep('Thank you! Have a nice day!', 'Teşekkürler! İyi günler!', [_thanks], 'Thanks, you too!',
        'Teşekkürler, size de!'),
  ]),
];
