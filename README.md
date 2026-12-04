<div align="center">

# ✍️ Imlo Go

**O‘zbek tilida diktant yozish, tez yozish mashqi va alifbo o‘girish ilovasi**

**🇺🇿 O‘zbekcha** · [🇬🇧 English](README.en.md)

[![Web](https://img.shields.io/badge/Web-app.imlogo.uz-5B4FCF)](https://app.imlogo.uz)
[![Release](https://img.shields.io/github/v/release/futzone/imlogo?label=so‘nggi%20reliz)](https://github.com/futzone/imlogo/releases/latest)
![Flutter](https://img.shields.io/badge/Flutter-Android%20·%20iOS%20·%20Web%20·%20Windows%20·%20macOS-02569B?logo=flutter)

<img src="docs/media/screenshots/home.png" alt="Imlo Go — asosiy sahifa" width="900">

</div>

**Imlo Go** — o‘zbek tilidagi savodxonlikni oshirish uchun ilova: audio diktantni eshitib yozasiz, tizim imlo xatolarini avtomatik topadi va baholaydi; tez yozish mashqida tezlik va aniqligingizni o‘lchaysiz; matnni lotin, yangi lotin va kirill alifbolari o‘rtasida o‘girasiz.

> Ilova interfeysi o‘zbek tilida (yangi lotin alifbosida).

## 🎬 Video namoyish

### ⌨️ Tez yozish

O‘zbekcha so‘zlar yoki gaplarda tez yozish mashqi: WPM, aniqlik, barqarorlik va soniyama-soniya grafik.

![Tez yozish mashqi](docs/media/videos/typing.gif)

📹 To‘liq sifatda: [typing.mp4](docs/media/videos/typing.mp4)

### 🎧 Diktant

Audioni eshitib matnni yozasiz — yakunda baho, ball va har bir xatoning turi (imloviy, punktuatsion, uslubiy, grafik) ko‘rsatiladi.

![Diktant yozish va natija](docs/media/videos/dictation.gif)

📹 To‘liq sifatda: [dictation.mp4](docs/media/videos/dictation.mp4)

### 🔤 Translator

Matn kiritilishi bilan lotin ↔ yangi lotin ↔ kirill o‘rtasida o‘giriladi; «Is’hoq», «as’hob» kabi istisnolar lug‘at asosida hisobga olinadi.

![Alifbolar o‘rtasida o‘girish](docs/media/videos/translator.gif)

📹 To‘liq sifatda: [translator.mp4](docs/media/videos/translator.mp4)

## 🖼 Skrinshotlar

| Tez yozish | Natija |
|---|---|
| <img src="docs/media/screenshots/typing.png" alt="Tez yozish"> | <img src="docs/media/screenshots/typing-result.png" alt="Tez yozish natijasi"> |

| Diktantlar ro‘yxati | Diktant qoidalari |
|---|---|
| <img src="docs/media/screenshots/dictation-list.png" alt="Diktantlar ro‘yxati"> | <img src="docs/media/screenshots/dictation-rules.png" alt="Diktant qoidalari"> |

| Diktant yozish | Diktant natijasi |
|---|---|
| <img src="docs/media/screenshots/dictation-writing.png" alt="Diktant yozish"> | <img src="docs/media/screenshots/dictation-result.png" alt="Diktant natijasi"> |

| Translator | Hamjamiyat |
|---|---|
| <img src="docs/media/screenshots/translator.png" alt="Translator"> | <img src="docs/media/screenshots/community.png" alt="Hamjamiyat va reyting"> |

| Gapiring (o‘zbekcha TTS) |
|---|
| <img src="docs/media/screenshots/gapiring.png" alt="Gapiring"> |

### 📱 Telefonda

<p align="center">
  <img src="docs/media/screenshots/m-home.png" alt="Asosiy" width="19%">
  <img src="docs/media/screenshots/m-typing.png" alt="Tez yozish" width="19%">
  <img src="docs/media/screenshots/m-dictation.png" alt="Diktant" width="19%">
  <img src="docs/media/screenshots/m-translator.png" alt="Translator" width="19%">
  <img src="docs/media/screenshots/m-gapiring.png" alt="Gapiring" width="19%">
</p>

## 🧠 Asosiy imkoniyatlar

- 🎧 **Audio diktantlar** — sinf va yoshga mos matnlar, erkak yoki ayol ovozi (AI ovozli diktantlar ham bor), tezlikni sekinlashtirish va 15 soniya orqaga qaytarish
- ✅ **Avtomatik tekshiruv** — imloviy, punktuatsion, uslubiy va grafik xatolar alohida ko‘rsatiladi, baho va ball qo‘yiladi
- ⌨️ **Tez yozish** — vaqt, so‘zlar va gaplar rejimlari; eski lotin, yangi lotin va kirill; tinish belgilari va raqamlar; WPM, aniqlik va grafik
- 🔤 **Translator** — lotin ↔ yangi lotin ↔ kirill, lug‘at asosidagi istisnolar bilan
- 🏆 **Hamjamiyat** — haftalik musobaqa, reytinglar (eng tez, eng faol, eng aniq), ommaviy profillar va qiyin so‘zlar
- 🗣 **Gapiring** — matnni o‘zbekcha ovozga aylantirish (TTS), model qurilmaning o‘zida ishlaydi; alohida ilova: [`gapiring/`](gapiring/README.md)
- 👤 **Hisob** — natijalar saqlanadi va qurilmalar o‘rtasida sinxronlanadi; ketma-ket kunlar (streak) va natijalar tarixi

## 📲 Platformalar va yuklab olish

| Platforma | Qayerdan |
|---|---|
| Web | [app.imlogo.uz](https://app.imlogo.uz) |
| Windows · macOS | [GitHub Releases](https://github.com/futzone/imlogo/releases/latest) |
| Android · iOS | manba koddan yig‘iladi (pastga qarang) |

Loyiha sayti: [imlogo.uz](https://imlogo.uz)

## 🚀 Texnologiyalar

- [Flutter](https://flutter.dev/) — barcha platformalar uchun yagona kod
- [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) — holatni boshqarish
- [`pocketbase`](https://pub.dev/packages/pocketbase) — hisoblar, reyting va natijalar uchun backend
- [`hive`](https://pub.dev/packages/hive) — qurilmadagi mahalliy saqlash
- [`audioplayers`](https://pub.dev/packages/audioplayers) — diktant audiolarini ijro etish
- `gapiring_core` (ONNX Runtime) — qurilmadagi o‘zbekcha TTS

## 📦 Loyihani ishga tushirish

```bash
git clone https://github.com/futzone/imlogo.git
cd imlogo
flutter pub get
flutter run
```

Web versiyasi uchun:

```bash
flutter run -d chrome
```

Batafsil hujjatlar: [`DOCS.md`](DOCS.md), [`docs/`](docs/)

## 🤝 Hissa qo‘shish

Hissa qo‘shmoqchi bo‘lsangiz, pull request oching yoki muammo (issue) yarating. Takliflar har doim xush kelibsiz!

## 📄 Litsenziya

MIT License
