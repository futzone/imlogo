<div align="center">

# ✍️ Imlo Go

**Uzbek dictation, typing practice and script conversion app**

[🇺🇿 O‘zbekcha](README.md) · **🇬🇧 English**

[![Web](https://img.shields.io/badge/Web-app.imlogo.uz-5B4FCF)](https://app.imlogo.uz)
[![Release](https://img.shields.io/github/v/release/futzone/imlogo?label=latest%20release)](https://github.com/futzone/imlogo/releases/latest)
![Flutter](https://img.shields.io/badge/Flutter-Android%20·%20iOS%20·%20Web%20·%20Windows%20·%20macOS-02569B?logo=flutter)

<img src="docs/media/screenshots/home.png" alt="Imlo Go — home screen" width="900">

</div>

**Imlo Go** is an app for improving Uzbek literacy: listen to an audio dictation and write it down while the app finds and grades your spelling mistakes automatically; measure your speed and accuracy in typing practice; convert text between the Latin, new Latin and Cyrillic Uzbek alphabets.

> The app interface is in Uzbek (new Latin alphabet).

## 🎬 Demo videos

### ⌨️ Typing practice

Typing practice on Uzbek words or sentences: WPM, accuracy, consistency and a second-by-second chart.

![Typing practice](docs/media/videos/typing.gif)

📹 Full quality: [typing.mp4](docs/media/videos/typing.mp4)

### 🎧 Dictation

Listen to the audio and type the text — at the end you get a grade, a score and the type of every mistake (spelling, punctuation, style, graphic).

![Writing a dictation and the result](docs/media/videos/dictation.gif)

📹 Full quality: [dictation.mp4](docs/media/videos/dictation.mp4)

### 🔤 Script converter

Text is converted between Latin ↔ new Latin ↔ Cyrillic as you type; exceptions such as “Is’hoq” are handled with a dictionary.

![Converting between alphabets](docs/media/videos/translator.gif)

📹 Full quality: [translator.mp4](docs/media/videos/translator.mp4)

## 🖼 Screenshots

| Typing | Result |
|---|---|
| <img src="docs/media/screenshots/typing.png" alt="Typing"> | <img src="docs/media/screenshots/typing-result.png" alt="Typing result"> |

| Dictation list | Dictation rules |
|---|---|
| <img src="docs/media/screenshots/dictation-list.png" alt="Dictation list"> | <img src="docs/media/screenshots/dictation-rules.png" alt="Dictation rules"> |

| Writing a dictation | Dictation result |
|---|---|
| <img src="docs/media/screenshots/dictation-writing.png" alt="Writing a dictation"> | <img src="docs/media/screenshots/dictation-result.png" alt="Dictation result"> |

| Script converter | Community |
|---|---|
| <img src="docs/media/screenshots/translator.png" alt="Translator"> | <img src="docs/media/screenshots/community.png" alt="Community and leaderboard"> |

| Gapiring (Uzbek TTS) |
|---|
| <img src="docs/media/screenshots/gapiring.png" alt="Gapiring"> |

### 📱 On mobile

<p align="center">
  <img src="docs/media/screenshots/m-home.png" alt="Home" width="19%">
  <img src="docs/media/screenshots/m-typing.png" alt="Typing" width="19%">
  <img src="docs/media/screenshots/m-dictation.png" alt="Dictation" width="19%">
  <img src="docs/media/screenshots/m-translator.png" alt="Translator" width="19%">
  <img src="docs/media/screenshots/m-gapiring.png" alt="Gapiring" width="19%">
</p>

## 🧠 Features

- 🎧 **Audio dictations** — texts by school grade and age, male or female voice (including AI-voiced dictations), slow playback and a 15-second rewind
- ✅ **Automatic checking** — spelling, punctuation, style and graphic mistakes are listed separately, with a grade and a score
- ⌨️ **Typing practice** — time, words and sentences modes; old Latin, new Latin and Cyrillic; punctuation and numbers; WPM, accuracy and a chart
- 🔤 **Script converter** — Latin ↔ new Latin ↔ Cyrillic, with dictionary-based exceptions
- 🏆 **Community** — weekly competition, leaderboards (fastest, most active, most accurate), public profiles and hard words
- 🗣 **Gapiring** — Uzbek text-to-speech that runs on the device itself; standalone app: [`gapiring/`](gapiring/README.md)
- 👤 **Account** — results are saved and synced across devices; day streaks and result history

## 📲 Platforms and downloads

| Platform | Where |
|---|---|
| Web | [app.imlogo.uz](https://app.imlogo.uz) |
| Windows · macOS | [GitHub Releases](https://github.com/futzone/imlogo/releases/latest) |
| Android · iOS | build from source (see below) |

Project website: [imlogo.uz](https://imlogo.uz)

## 🚀 Tech stack

- [Flutter](https://flutter.dev/) — one codebase for every platform
- [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) — state management
- [`pocketbase`](https://pub.dev/packages/pocketbase) — backend for accounts, leaderboards and results
- [`hive`](https://pub.dev/packages/hive) — local on-device storage
- [`audioplayers`](https://pub.dev/packages/audioplayers) — dictation audio playback
- `gapiring_core` (ONNX Runtime) — on-device Uzbek TTS

## 📦 Getting started

```bash
git clone https://github.com/futzone/imlogo.git
cd imlogo
flutter pub get
flutter run
```

For the web version:

```bash
flutter run -d chrome
```

More documentation: [`DOCS.md`](DOCS.md), [`docs/`](docs/)

## 🤝 Contributing

Pull requests and issues are welcome — suggestions are always appreciated!

## 📄 License

MIT License
