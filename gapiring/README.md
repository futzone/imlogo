<p align="center"><img src="app/assets/brand/logo.svg" width="96" alt="Gapiring"></p>

# Gapiring — o'zbek TTS ilovasi (macOS · Windows · Android)

[Gapiring v2](https://huggingface.co/islomov/gapi-uz-gapiring-v2) modelini oddiy foydalanuvchi uchun ilova qilib beradi.
Python ham, `pip` ham kerak emas: hamma narsa Flutter (Dart) va ONNX Runtime (FFI) orqali ishlaydi.

## Tuzilishi

Bu papka imlogo repo'sining bir qismi: yadro (`core/`) ham Gapiring ilovasida, ham Imlo Go'ning
"Gapiring" bo'limida ishlatiladi. Saytdagi brauzer (WASM) versiyasi `imlogo-uz` repo'sida.

```
core/lib/          gapiring_core paketi (Imlo Go va Gapiring ilovasi uchun umumiy)
  gapiring_core.dart   web'da ham ishlaydigan qism: matn, normalizator, katalog, WAV, nomlar
  native.dart          qurilmadagi inference (dart:ffi + ONNX Runtime) va yuklab olish (dart:io)
  src/
    pocket_text.dart     rol/uslub teglari, matn bo'laklash, Unigram tokenizer (Python bilan bir xil ID)
    normalizer.dart      har doim avtomatik: kirill/yangi alifbo→lotin, raqam, sana, vaqt, telefon, pul,
                         foiz, birliklar, rim raqamlari → so'z (nutq tuzilmasi + Gapiring frontend shakllari)
    translit.dart        imlogo'ning lib/src/core/translit/translit.dart nusxasi (lotin ↔ kirill ↔ yangi alifbo, lug'at bilan)
    ort_raw.dart         ONNX Runtime C API ustida zero-copy yordamchi funksiyalar
    pocket_engine.dart   generatsiya sikli (flow_lm_main → flow_lm_flow → mimi_decoder)
    tts_worker.dart      engine fon isolate'da ishlaydi, UI qotmaydi
    catalog.dart / device_info.dart / downloader.dart   modellar, qurilmani tekshirish, yuklab olish
    labels.dart / speak_options.dart                    o'zbekcha nomlar, generatsiya sozlamalari
app/lib/           Gapiring ilovasi (macOS · Windows · Android)
  server/          127.0.0.1 da MCP (Streamable HTTP) va REST server
  ui/              onboarding, Studio, Tarix, Modellar, AI ulanish; i18n.dart (UI kirillda), theme.dart (qorong'i/yorug')
```

## Model tanlash

| Qurilma | Tavsiya | Boshqalar |
|---|---|---|
| Telefon, < 6 GB RAM yoki < 4 yadro | Edge (118 MB) | Large → "High performance" |
| Kompyuter, 6 GB RAM va undan ko'p | Large int8 (346 MB) | Large Pro → "High performance" |

RAM yoki disk yetmasa, model "Qurilma uchun og'ir" deb belgilanadi.

## MCP

Ilova ochiq turganda server `http://127.0.0.1:8765/mcp` manzilida ishlaydi. Unga faqat shu kompyuterdan ulanish mumkin,
begona `Origin` bilan kelgan so'rovlar rad etiladi.

Tool'lar:
- `speak_aloud` — matnni kompyuter karnayidan aytib beradi
- `synthesize_speech` — WAV fayl yaratadi
- `list_voices_and_styles` — ovozlar, rollar va uslublar ro'yxati

```
claude mcp add --transport http gapiring http://127.0.0.1:8765/mcp
```

REST: `POST /v1/audio/speech {"input": "...", "voice": "f1", "role": "assistant", "manner": "warm"}` → WAV.

## Yig'ish

```
cd app
flutter build macos --release                 # → DMG: .github/workflows/build.yml ga qarang
flutter build apk --release --split-per-abi
flutter build windows --release && iscc windows\installer\gapiring.iss   # faqat Windows'da
```

Uchala platforma imlogo repo'sidagi `.github/workflows/gapiring-release.yml` orqali yig'iladi:
`gapiring-v<versiya>` tegi (masalan `gapiring-v1.0.0`, `app/pubspec.yaml` versiyasiga mos) yoki qo'lda ishga tushirish.
Reliz futzone/imlogo GitHub Releases'ga chiqadi (`make_latest: false`, Imlo Go'ning "latest" relizi o'zgarmaydi),
PocketBase'ga `gapiring-windows|macos|android` bo'lib yoziladi va sayt `/yuklab-olish/gapiring-<platforma>` orqali beradi.

## Tekshiruv

```
cd core && flutter test                         # normalizator
cd app && GAPIRING_MODEL=<edge papkasi> GAPIRING_OUT=out.wav ORT_DYLIB=<libonnxruntime.dylib> flutter test test/smoke_test.dart
GAPIRING_DL_ROOT=<papka> flutter test test/download_test.dart
```

## Tarqatishdan oldin

- **macOS:** Developer ID imzosi va notarizatsiya. Busiz Gatekeeper ilovani bloklaydi.
- **Windows:** kod imzolash sertifikati. Busiz SmartScreen ogohlantirish chiqaradi.
- **Litsenziya:** ilovada kredit ko'rsatilishi shart: "Gapiring by Gapi, an adaptation of Kyutai Pocket TTS" (CC BY 4.0).
