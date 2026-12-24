import 'package:flutter/material.dart';
import '../widgets/motion_art.dart';

class LangCardItem {
  final String term;
  final String reading; // romaji / pinyin / IPA
  final String meaning;
  final String example;
  final String exampleMeaning;

  const LangCardItem({
    required this.term,
    required this.reading,
    required this.meaning,
    required this.example,
    required this.exampleMeaning,
  });
}

class LangQuestion {
  final String prompt;
  final String subtitle;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final bool isWordBuild;
  final List<String> targetWords;

  const LangQuestion({
    required this.prompt,
    this.subtitle = '',
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.isWordBuild = false,
    this.targetWords = const [],
  });
}

class LangUnit {
  final String id;
  final int level;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<LangCardItem> cards;
  final List<LangQuestion> questions;

  const LangUnit({
    required this.id,
    required this.level,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.cards,
    required this.questions,
  });
}

class LanguageCourse {
  final String code; // en, de, ja, zh
  final String name;
  final String nativeName;
  final String shortCode;
  final Color color;
  final String tagline;
  final List<LangUnit> units;

  const LanguageCourse({
    required this.code,
    required this.name,
    required this.nativeName,
    required this.shortCode,
    required this.color,
    required this.tagline,
    required this.units,
  });

  static const List<LanguageCourse> all = [
    // ==================== ENGLISH ====================
    LanguageCourse(
      code: 'en',
      name: 'Inggris',
      nativeName: 'English',
      shortCode: 'EN',
      color: Editorial.periwinkle,
      tagline: 'Percakapan harian, kerja & traveling',
      units: [
        LangUnit(
          id: 'en_1',
          level: 1,
          title: 'Salam & Kenalan',
          subtitle: 'Level 1 • Dasar',
          icon: Icons.waving_hand_rounded,
          cards: [
            LangCardItem(
              term: 'How are you doing?',
              reading: '/haʊ ɑːr juː ˈduː.ɪŋ/',
              meaning: 'Apa kabarmu?',
              example: 'Hey! How are you doing today?',
              exampleMeaning: 'Hai! Apa kabarmu hari ini?',
            ),
            LangCardItem(
              term: 'Nice to meet you',
              reading: '/naɪs tə miːt juː/',
              meaning: 'Senang bertemu denganmu',
              example: 'I am Raka. Nice to meet you!',
              exampleMeaning: 'Aku Raka. Senang bertemu denganmu!',
            ),
            LangCardItem(
              term: 'Take care',
              reading: '/teɪk ker/',
              meaning: 'Hati-hati / jaga diri ya',
              example: 'See you tomorrow, take care!',
              exampleMeaning: 'Sampai jumpa besok, jaga diri ya!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa arti "Nice to meet you"?',
              options: ['Sampai jumpa', 'Senang bertemu denganmu', 'Maafkan aku', 'Selamat malam'],
              correctIndex: 1,
              explanation: 'Dipakai saat pertama kali berkenalan dengan seseorang.',
            ),
            LangQuestion(
              prompt: 'Susun kalimat: "Apa kabarmu hari ini?"',
              isWordBuild: true,
              options: ['today?', 'are', 'How', 'doing', 'you'],
              targetWords: ['How', 'are', 'you', 'doing', 'today?'],
              correctIndex: 0,
              explanation: 'Urutan alami dalam bahasa Inggris: How are you doing today?',
            ),
            LangQuestion(
              prompt: 'Ungkapan santai untuk "jaga diri ya":',
              options: ['Take care', 'Look out', 'Sit down', 'Wake up'],
              correctIndex: 0,
              explanation: '"Take care" ramah dipakai saat berpamitan.',
            ),
          ],
        ),
        LangUnit(
          id: 'en_2',
          level: 2,
          title: 'Makan & Kafe',
          subtitle: 'Level 2 • Kafe',
          icon: Icons.local_cafe_rounded,
          cards: [
            LangCardItem(
              term: 'Can I get the menu?',
              reading: '/kæn aɪ ɡet ðə ˈmen.juː/',
              meaning: 'Boleh minta menunya?',
              example: 'Excuse me, can I get the menu?',
              exampleMeaning: 'Permisi, boleh minta menunya?',
            ),
            LangCardItem(
              term: 'I will have a coffee',
              reading: '/aɪ wɪl hæv ə ˈkɒf.i/',
              meaning: 'Saya pesan kopi satu',
              example: 'I will have an iced coffee, please.',
              exampleMeaning: 'Saya pesan es kopi, ya.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Cara sopan meminta bon tagihan:',
              options: ['Could I have the bill?', 'Give me money!', 'Where is my bed?', 'Let us run'],
              correctIndex: 0,
              explanation: '"Could I have..." terdengar jauh lebih sopan di restoran.',
            ),
            LangQuestion(
              prompt: 'Susun: "Saya pesan es kopi"',
              isWordBuild: true,
              options: ['coffee', 'will', 'I', 'have', 'iced', 'an'],
              targetWords: ['I', 'will', 'have', 'an', 'iced', 'coffee'],
              correctIndex: 0,
              explanation: 'Pola pesan makanan/minuman natural: I will have + pesanan.',
            ),
          ],
        ),
        LangUnit(
          id: 'en_3',
          level: 3,
          title: 'Jadwal & Rutinitas',
          subtitle: 'Level 3 • Produktif',
          icon: Icons.schedule_rounded,
          cards: [
            LangCardItem(
              term: 'Let us catch up later',
              reading: '/let ʌs kætʃ ʌp ˈleɪ.tər/',
              meaning: 'Nanti kita ngobrol lagi ya',
              example: 'I am busy now, let us catch up later.',
              exampleMeaning: 'Aku sibuk sekarang, nanti ngobrol lagi ya.',
            ),
            LangCardItem(
              term: 'I go for a run every evening',
              reading: '/aɪ ɡoʊ fɔːr ə rʌn/',
              meaning: 'Aku lari setiap sore',
              example: 'I go for a run at 5 PM.',
              exampleMeaning: 'Aku pergi lari jam 5 sore.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Arti idiom "catch up"?',
              options: ['Tidur siang', 'Ngobrol & update kabar', 'Marah', 'Lupa waktu'],
              correctIndex: 1,
              explanation: '"Catch up" sangat populer dipakai bersama teman.',
            ),
          ],
        ),
        LangUnit(
          id: 'en_4',
          level: 4,
          title: 'Traveling & Arah',
          subtitle: 'Level 4 • Wisata',
          icon: Icons.flight_takeoff_rounded,
          cards: [
            LangCardItem(
              term: 'Where is the train station?',
              reading: '/wer ɪz ðə treɪn ˈsteɪ.ʃən/',
              meaning: 'Di mana stasiun kereta?',
              example: 'Excuse me, where is the train station?',
              exampleMeaning: 'Permisi, di mana stasiun kereta?',
            ),
            LangCardItem(
              term: 'Go straight and turn left',
              reading: '/ɡoʊ streɪt ænd tɜːrn left/',
              meaning: 'Jalan lurus lalu belok kiri',
              example: 'Go straight and turn left at the park.',
              exampleMeaning: 'Lurus lalu belok kiri di taman.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa arti "turn left"?',
              options: ['Belok kanan', 'Belok kiri', 'Berhenti', 'Balik arah'],
              correctIndex: 1,
              explanation: '"Left" = kiri, "Right" = kanan.',
            ),
          ],
        ),
        LangUnit(
          id: 'en_5',
          level: 5,
          title: 'Obrolan Santai',
          subtitle: 'Level 5 • Mahir',
          icon: Icons.forum_rounded,
          cards: [
            LangCardItem(
              term: 'Sounds like a plan!',
              reading: '/saʊndz laɪk ə plæn/',
              meaning: 'Kedengarannya ide bagus!',
              example: 'Running at 5 PM? Sounds like a plan!',
              exampleMeaning: 'Lari jam 5 sore? Ide bagus tuh!',
            ),
            LangCardItem(
              term: 'Keep it up!',
              reading: '/kiːp ɪt ʌp/',
              meaning: 'Pertahankan semangatmu!',
              example: 'You finished 5 tasks today. Keep it up!',
              exampleMeaning: 'Kamu beresin 5 tugas hari ini. Pertahankan!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Kapan memakai "Sounds like a plan!"?',
              options: ['Saat menolak ajakan', 'Saat setuju dengan rencana', 'Saat lapar', 'Saat mengantuk'],
              correctIndex: 1,
              explanation: 'Dipakai santai untuk menyetujui ajakan atau ide teman.',
            ),
          ],
        ),
      ],
    ),

    // ==================== GERMAN ====================
    LanguageCourse(
      code: 'de',
      name: 'Jerman',
      nativeName: 'Deutsch',
      shortCode: 'DE',
      color: Editorial.amber,
      tagline: 'Salam, angka, kafe & budaya Jerman',
      units: [
        LangUnit(
          id: 'de_1',
          level: 1,
          title: 'Hallo & Kenalan',
          subtitle: 'Level 1 • Dasar',
          icon: Icons.emoji_people_rounded,
          cards: [
            LangCardItem(
              term: 'Guten Morgen',
              reading: 'GUU-ten MOR-gen',
              meaning: 'Selamat pagi',
              example: 'Guten Morgen! Wie geht es dir?',
              exampleMeaning: 'Selamat pagi! Apa kabarmu?',
            ),
            LangCardItem(
              term: 'Ich heiße...',
              reading: 'ikh HAI-se...',
              meaning: 'Nama saya...',
              example: 'Hallo, ich heiße Budi.',
              exampleMeaning: 'Halo, nama saya Budi.',
            ),
            LangCardItem(
              term: 'Danke schön',
              reading: 'DAN-ke syoen',
              meaning: 'Terima kasih banyak',
              example: 'Danke schön für deine Hilfe!',
              exampleMeaning: 'Terima kasih banyak atas bantuanmu!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa arti "Guten Morgen"?',
              options: ['Selamat malam', 'Selamat pagi', 'Permisi', 'Sampai jumpa'],
              correctIndex: 1,
              explanation: '"Morgen" berarti pagi hari dalam bahasa Jerman.',
            ),
            LangQuestion(
              prompt: 'Susun: "Nama saya Budi"',
              isWordBuild: true,
              options: ['Budi', 'Ich', 'heiße'],
              targetWords: ['Ich', 'heiße', 'Budi'],
              correctIndex: 0,
              explanation: '"Ich heiße..." adalah cara paling umum memperkenalkan nama.',
            ),
            LangQuestion(
              prompt: 'Cara bilang "Terima kasih banyak":',
              options: ['Bitte', 'Entschuldigung', 'Danke schön', 'Tschüss'],
              correctIndex: 2,
              explanation: '"Tschüss" artinya dadah, "Danke schön" artinya terima kasih banyak.',
            ),
          ],
        ),
        LangUnit(
          id: 'de_2',
          level: 2,
          title: 'Pesan Makan',
          subtitle: 'Level 2 • Kafe',
          icon: Icons.bakery_dining_rounded,
          cards: [
            LangCardItem(
              term: 'Ein Wasser, bitte',
              reading: 'ain VAS-er, BI-te',
              meaning: 'Satu air putih, tolong',
              example: 'Ich möchte ein Wasser, bitte.',
              exampleMeaning: 'Saya ingin satu air putih, tolong.',
            ),
            LangCardItem(
              term: 'Die Rechnung, bitte',
              reading: 'di REKH-nung, BI-te',
              meaning: 'Minta tagihannya, tolong',
              example: 'Entschuldigung, die Rechnung bitte!',
              exampleMeaning: 'Permisi, minta tagihannya ya!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: '"Wasser" artinya apa?',
              options: ['Roti', 'Air', 'Kopi', 'Buku'],
              correctIndex: 1,
              explanation: 'Huruf "W" Jerman selalu dibaca seperti "V" Indonesia.',
            ),
          ],
        ),
        LangUnit(
          id: 'de_3',
          level: 3,
          title: 'Arah & Jadwal',
          subtitle: 'Level 3 • Kota',
          icon: Icons.explore_rounded,
          cards: [
            LangCardItem(
              term: 'Ich lese ein Buch',
              reading: 'ikh LEE-ze ain bukh',
              meaning: 'Saya membaca sebuah buku',
              example: 'Morgen lese ich ein Buch.',
              exampleMeaning: 'Besok aku membaca sebuah buku.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa arti "ein Buch"?',
              options: ['Sebuah sepatu', 'Sebuah buku', 'Sebuah meja', 'Sebuah apel'],
              correctIndex: 1,
              explanation: 'Das Buch = buku.',
            ),
          ],
        ),
        LangUnit(
          id: 'de_4',
          level: 4,
          title: 'Angka & Waktu',
          subtitle: 'Level 4 • Harian',
          icon: Icons.access_time_rounded,
          cards: [
            LangCardItem(
              term: 'Wie spät ist es?',
              reading: 'vi sy-PEET ist es',
              meaning: 'Jam berapa sekarang?',
              example: 'Entschuldigung, wie spät ist es?',
              exampleMeaning: 'Permisi, jam berapa sekarang?',
            ),
            LangCardItem(
              term: 'Es ist fünf Uhr',
              reading: 'es ist fuenf uur',
              meaning: 'Sekarang jam lima',
              example: 'Wir treffen uns um fünf Uhr.',
              exampleMeaning: 'Kita ketemu jam lima.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa arti "Wie spät ist es?"?',
              options: ['Siapa namamu?', 'Jam berapa sekarang?', 'Kamu di mana?', 'Berapa harganya?'],
              correctIndex: 1,
              explanation: '"Spät" secara harfiah berarti telat/larut, dipakai untuk menanyakan jam.',
            ),
          ],
        ),
        LangUnit(
          id: 'de_5',
          level: 5,
          title: 'Semangat & Hobi',
          subtitle: 'Level 5 • Mahir',
          icon: Icons.auto_awesome_rounded,
          cards: [
            LangCardItem(
              term: 'Ich gehe joggen',
              reading: 'ikh GEE-e JOG-en',
              meaning: 'Aku pergi jogging',
              example: 'Heute Abend gehe ich joggen.',
              exampleMeaning: 'Sore ini aku pergi jogging.',
            ),
            LangCardItem(
              term: 'Viel Erfolg!',
              reading: 'fiil er-FOLK',
              meaning: 'Semoga sukses!',
              example: 'Viel Erfolg bei deinem Projekt!',
              exampleMeaning: 'Semoga sukses dengan proyekmu!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Ucapan Jerman untuk "Semoga sukses!":',
              options: ['Viel Erfolg!', 'Gute Nacht!', 'Kein Problem', 'Auf Wiedersehen'],
              correctIndex: 0,
              explanation: '"Erfolg" berarti keberhasilan/sukses.',
            ),
          ],
        ),
      ],
    ),

    // ==================== JAPANESE ====================
    LanguageCourse(
      code: 'ja',
      name: 'Jepang',
      nativeName: '日本語',
      shortCode: 'JP',
      color: Editorial.orchid,
      tagline: 'Hiragana, salam, makanan & wisata Jepang',
      units: [
        LangUnit(
          id: 'ja_1',
          level: 1,
          title: 'Salam Jepang',
          subtitle: 'Level 1 • Pemula',
          icon: Icons.temple_buddhist_rounded,
          cards: [
            LangCardItem(
              term: 'こんにちは',
              reading: 'Konnichiwa',
              meaning: 'Halo / Selamat siang',
              example: 'こんにちは、元気ですか？',
              exampleMeaning: 'Halo, apa kabar?',
            ),
            LangCardItem(
              term: 'ありがとうございます',
              reading: 'Arigatou gozaimasu',
              meaning: 'Terima kasih banyak (sopan)',
              example: '手伝ってくれてありがとうございます。',
              exampleMeaning: 'Terima kasih banyak sudah membantu.',
            ),
            LangCardItem(
              term: 'おはよう',
              reading: 'Ohayou',
              meaning: 'Selamat pagi (santai)',
              example: 'みんな、おはよう！',
              exampleMeaning: 'Semuanya, selamat pagi!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Bagaimana membaca "こんにちは"?',
              options: ['Sayounara', 'Konnichiwa', 'Ohayou', 'Oyasumi'],
              correctIndex: 1,
              explanation: 'Huruf は (ha) di akhir salam dibaca "wa" -> Konnichiwa.',
            ),
            LangQuestion(
              prompt: 'Ucapan sopan untuk terima kasih banyak:',
              options: ['Sumimasen', 'Arigatou gozaimasu', 'Itadakimasu', 'Gomen'],
              correctIndex: 1,
              explanation: 'Tambahan "gozaimasu" membuatnya sopan untuk semua situasi.',
            ),
          ],
        ),
        LangUnit(
          id: 'ja_2',
          level: 2,
          title: 'Makan & Ramen',
          subtitle: 'Level 2 • Kuliner',
          icon: Icons.ramen_dining_rounded,
          cards: [
            LangCardItem(
              term: 'いただきます',
              reading: 'Itadakimasu',
              meaning: 'Selamat makan (sebelum makan)',
              example: 'ラーメン、いただきます！',
              exampleMeaning: 'Ramennya, selamat makan!',
            ),
            LangCardItem(
              term: 'おいしい！',
              reading: 'Oishii!',
              meaning: 'Enak sekali!',
              example: 'このすしはおいしいです。',
              exampleMeaning: 'Sushi ini enak banget.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa yang diucapkan sebelum mulai makan di Jepang?',
              options: ['Itadakimasu', 'Oyasumi', 'Arigatou', 'Konbanwa'],
              correctIndex: 0,
              explanation: 'Itadakimasu adalah ungkapan syukur sebelum makan.',
            ),
          ],
        ),
        LangUnit(
          id: 'ja_3',
          level: 3,
          title: 'Hobi & Lari',
          subtitle: 'Level 3 • Harian',
          icon: Icons.directions_run_rounded,
          cards: [
            LangCardItem(
              term: '本を読みます',
              reading: 'Hon o yomimasu',
              meaning: 'Membaca buku',
              example: '明日、本を読みます。',
              exampleMeaning: 'Besok aku akan membaca buku.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: '"Hon o yomimasu" artinya:',
              options: ['Makan nasi', 'Membaca buku', 'Lari pagi', 'Tidur cepat'],
              correctIndex: 1,
              explanation: '本 (hon) = buku, 読みます (yomimasu) = membaca.',
            ),
          ],
        ),
        LangUnit(
          id: 'ja_4',
          level: 4,
          title: 'Wisata Jepang',
          subtitle: 'Level 4 • Traveling',
          icon: Icons.train_rounded,
          cards: [
            LangCardItem(
              term: 'すみません',
              reading: 'Sumimasen',
              meaning: 'Permisi / Maaf',
              example: 'すみません、えきはどこですか？',
              exampleMeaning: 'Permisi, di mana stasiunnya?',
            ),
            LangCardItem(
              term: 'いくらですか？',
              reading: 'Ikura desu ka?',
              meaning: 'Berapa harganya?',
              example: 'これはいくらですか？',
              exampleMeaning: 'Ini berapa harganya?',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Cara menanyakan harga di Jepang:',
              options: ['Ikura desu ka?', 'Ogenki desu ka?', 'Doko desu ka?', 'Nanji desu ka?'],
              correctIndex: 0,
              explanation: '"Ikura" artinya berapa harga.',
            ),
          ],
        ),
        LangUnit(
          id: 'ja_5',
          level: 5,
          title: 'Semangat & Teman',
          subtitle: 'Level 5 • Mahir',
          icon: Icons.favorite_rounded,
          cards: [
            LangCardItem(
              term: 'がんばって！',
              reading: 'Ganbatte!',
              meaning: 'Semangat ya!',
              example: 'テスト、がんばって！',
              exampleMeaning: 'Semangat ujiannya ya!',
            ),
            LangCardItem(
              term: 'またあした！',
              reading: 'Mata ashita!',
              meaning: 'Sampai jumpa besok!',
              example: 'ありがとう、またあした！',
              exampleMeaning: 'Makasih, sampai besok ya!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa arti "Ganbatte!"?',
              options: ['Selamat tidur', 'Semangat ya!', 'Enak sekali', 'Maafkan aku'],
              correctIndex: 1,
              explanation: '"Ganbatte" dipakai untuk menyemangati teman.',
            ),
          ],
        ),
      ],
    ),

    // ==================== MANDARIN ====================
    LanguageCourse(
      code: 'zh',
      name: 'Mandarin',
      nativeName: '中文',
      shortCode: 'ZH',
      color: Editorial.orange,
      tagline: 'Hanzi, pinyin bernada & obrolan sehari-hari',
      units: [
        LangUnit(
          id: 'zh_1',
          level: 1,
          title: 'Pinyin & Salam',
          subtitle: 'Level 1 • Dasar',
          icon: Icons.translate_rounded,
          cards: [
            LangCardItem(
              term: '你好',
              reading: 'Nǐ hǎo',
              meaning: 'Halo!',
              example: '你好！很高兴认识你。',
              exampleMeaning: 'Halo! Senang berkenalan denganmu.',
            ),
            LangCardItem(
              term: '谢谢',
              reading: 'Xiè xie',
              meaning: 'Terima kasih',
              example: '谢谢你的帮助！',
              exampleMeaning: 'Terima kasih atas bantuanmu!',
            ),
            LangCardItem(
              term: '早上好',
              reading: 'Zǎo shang hǎo',
              meaning: 'Selamat pagi',
              example: '早上好，今天天气真好！',
              exampleMeaning: 'Selamat pagi, cuaca hari ini cerah banget!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Pinyin untuk "你好" adalah:',
              options: ['Xiè xie', 'Nǐ hǎo', 'Zài jiàn', 'Bù kè qì'],
              correctIndex: 1,
              explanation: '你 (nǐ) = kamu, 好 (hǎo) = baik -> Nǐ hǎo = Halo!',
            ),
            LangQuestion(
              prompt: 'Arti "谢谢 (Xiè xie)" adalah:',
              options: ['Maaf', 'Terima kasih', 'Sampai jumpa', 'Tolong'],
              correctIndex: 1,
              explanation: 'Suku kata kedua dibaca ringan (netral).',
            ),
          ],
        ),
        LangUnit(
          id: 'zh_2',
          level: 2,
          title: 'Makan & Minum',
          subtitle: 'Level 2 • Harian',
          icon: Icons.rice_bowl_rounded,
          cards: [
            LangCardItem(
              term: '你吃饭了吗？',
              reading: 'Nǐ chī fàn le ma?',
              meaning: 'Kamu sudah makan?',
              example: '早上好！你吃饭了吗？',
              exampleMeaning: 'Selamat pagi! Sudah makan belum?',
            ),
            LangCardItem(
              term: '我要喝水',
              reading: 'Wǒ yào hē shuǐ',
              meaning: 'Saya mau minum air',
              example: '跑步后我要喝水。',
              exampleMeaning: 'Habis lari aku mau minum air.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Ungkapan klasik sapaan "Kamu sudah makan?":',
              options: ['Nǐ chī fàn le ma?', 'Zài jiàn', 'Wǒ hěn hǎo', 'Duì bu qǐ'],
              correctIndex: 0,
              explanation: 'Di budaya Tionghoa, bertanya sudah makan adalah tanda perhatian hangat.',
            ),
          ],
        ),
        LangUnit(
          id: 'zh_3',
          level: 3,
          title: 'Membaca & Target',
          subtitle: 'Level 3 • Produktif',
          icon: Icons.menu_book_rounded,
          cards: [
            LangCardItem(
              term: '看书',
              reading: 'Kàn shū',
              meaning: 'Membaca buku',
              example: '明天我要看书。',
              exampleMeaning: 'Besok aku mau membaca buku.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Apa arti "看书 (Kàn shū)"?',
              options: ['Beli baju', 'Membaca buku', 'Lari sore', 'Minum kopi'],
              correctIndex: 1,
              explanation: '看 (kàn) = lihat/baca, 书 (shū) = buku.',
            ),
          ],
        ),
        LangUnit(
          id: 'zh_4',
          level: 4,
          title: 'Angka & Belanja',
          subtitle: 'Level 4 • Belanja',
          icon: Icons.shopping_bag_rounded,
          cards: [
            LangCardItem(
              term: '多少钱？',
              reading: 'Duō shao qián?',
              meaning: 'Berapa harganya?',
              example: '这个多少钱？',
              exampleMeaning: 'Barang ini berapa harganya?',
            ),
            LangCardItem(
              term: '太贵了！',
              reading: 'Tài guì le!',
              meaning: 'Terlalu mahal!',
              example: '太贵了，便宜一点吧。',
              exampleMeaning: 'Mahal banget, kurangin dikit dong.',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Cara menanyakan "Berapa harganya?":',
              options: ['Duō shao qián?', 'Nǐ jiào shénme?', 'Zài jiàn', 'Màn zǒu'],
              correctIndex: 0,
              explanation: '钱 (qián) berarti uang.',
            ),
          ],
        ),
        LangUnit(
          id: 'zh_5',
          level: 5,
          title: 'Semangat & Rencana',
          subtitle: 'Level 5 • Mahir',
          icon: Icons.rocket_launch_rounded,
          cards: [
            LangCardItem(
              term: '加油！',
              reading: 'Jiā yóu!',
              meaning: 'Semangat! / Gaspol!',
              example: '明天一起跑步，加油！',
              exampleMeaning: 'Besok lari bareng, semangat!',
            ),
            LangCardItem(
              term: '明天见',
              reading: 'Míng tiān jiàn',
              meaning: 'Sampai jumpa besok',
              example: '晚安，明天见！',
              exampleMeaning: 'Selamat malam, sampai besok!',
            ),
          ],
          questions: [
            LangQuestion(
              prompt: 'Ucapan populer Mandarin untuk "Semangat!":',
              options: ['Jiā yóu!', 'Duì bu qǐ', 'Hěn lèi', 'Méi guān xi'],
              correctIndex: 0,
              explanation: 'Secara harfiah "tambah bensin!", sangat populer di semua situasi.',
            ),
          ],
        ),
      ],
    ),
  ];

  static LanguageCourse byCode(String code) =>
      all.firstWhere((c) => c.code == code, orElse: () => all.first);
}
