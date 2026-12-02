import 'package:dication/src/core/constants/app_constants.dart';
import 'package:dication/src/core/theme/app_theme.dart';
import 'package:dication/src/ui/widgets/app_buttons.dart';
import 'package:dication/src/ui/widgets/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Gapiring ilovasi platformalari. Fayllar futzone/imlogo GitHub relizlarida,
/// sayt `/yuklab-olish/gapiring-<platforma>` orqali oxirgi versiyaga yönaltiradi.
enum GapiringPlatform {
  macos('macOS', Icons.laptop_mac, 'DMG · macOS 13.3 va yangi', 'gapiring-macos'),
  windows('Windows', Icons.desktop_windows_outlined, "EXE örnatuvçi · Windows 10/11", 'gapiring-windows'),
  android('Android', Icons.android, 'APK · Android 7+ (arm64)', 'gapiring-android');

  final String title;
  final IconData icon;
  final String note;
  final String slug;
  const GapiringPlatform(this.title, this.icon, this.note, this.slug);

  String get url => '${AppConstants.website}/yuklab-olish/$slug';
}

const _quarantineCommand = 'xattr -dr com.apple.quarantine /Applications/Gapiring.app';

/// Yuklab olişni boşlaydi va tizim ogohlantirişini qanday ötiş haqida dialog körsatadi.
Future<void> downloadGapiring(BuildContext context, GapiringPlatform p) async {
  launchUrlString(p.url, mode: LaunchMode.externalApplication);
  await showDialog<void>(context: context, builder: (_) => InstallGuideDialog(platform: p));
}

class InstallGuideDialog extends StatelessWidget {
  final GapiringPlatform platform;
  const InstallGuideDialog({super.key, required this.platform});

  @override
  Widget build(BuildContext context) {
    final (title, intro, steps, extra) = switch (platform) {
      GapiringPlatform.windows => (
          'Windows ogohlantirsa',
          "Ilova hali raqamli imzo bilan imzolanmagan, şuning uçun Windows SmartScreen birinçi işga tuşirişda "
              "«Windows protected your PC» («Windows kompyuterni himoya qildi») oynasini körsatadi. Bu xavfli degani emas.",
          [
            "Yuklab olingan Gapiring-Windows-Setup.exe faylini oçing.",
            "Kök oynada «More info» («Batafsil ma'lumot» / «Подробнее») yozuvini bosing.",
            "Paydo bölgan «Run anyway» («Baribir işga tuşiriş» / «Выполнить в любом случае») tugmasini bosing.",
            "Örnatuvçidagi qadamlarni bajaring — Gapiring Start menyusida va iş stolida paydo böladi.",
          ],
          null,
        ),
      GapiringPlatform.macos => (
          'macOS bloklasa',
          "Ilova Apple tomonidan notarizatsiya qilinmagan, şuning uçun macOS birinçi oçilişda "
              "«Gapiring cannot be opened» yoki «Apple could not verify…» deb oçmay qöyadi.",
          [
            "DMG ni oçing va Gapiring ilovasini Applications papkasiga sudrab taşlang.",
            "Gapiring ilovasini bir marta oçib köring — ogohlantiriş çiqadi, «Done» / «OK» ni bosing.",
            "System Settings (Tizim sozlamalari) → Privacy & Security (Maxfiylik va xavfsizlik) ga kiring.",
            "Pastga tuşing: «Gapiring was blocked…» yonidagi «Open Anyway» («Baribir oçiş») ni bosing va parolni kiriting.",
            "macOS 14 va eskiroqda: Finder'da ilovani öng tugma bilan bosib «Open» («Oçiş») ni tanlaş ham kifoya.",
          ],
          const _CommandBox(
            label: "Yoki Terminal orqali bitta buyruq (karantin belgisini olib taşlaydi):",
            command: _quarantineCommand,
          ),
        ),
      GapiringPlatform.android => (
          "Android örnatmasa",
          "APK Google Play'dan emas, şuning uçun telefon avval ruxsat söraydi.",
          [
            "Yuklab olingan Gapiring-Android.apk ni oçing.",
            "«Bu manbadan ilova örnatişga ruxsat berilmagan» desa: Sozlamalar → «Noma'lum ilovalarni örnatiş» → brauzeringizga ruxsat bering.",
            "Play Protect ogohlantirsa: «Batafsil» → «Baribir örnatiş» («Install anyway»).",
            "Ilova 64-bitli (arm64) telefonlar uçun. Eski 32-bitli telefonlar uçun armv7 versiyasi relizlar sahifasida.",
          ],
          null,
        ),
    };

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card + 4)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(platform.icon, color: AppColors.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Yuklab olinmoqda…', style: AppText.label()),
                    const SizedBox(height: 2),
                    Text(title, style: AppText.heading(20)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Text(intro, style: AppText.body(14, color: AppColors.muted)),
              const SizedBox(height: 16),
              for (var i = 0; i < steps.length; i++) _Step(n: i + 1, text: steps[i]),
              if (extra != null) ...[const SizedBox(height: 6), extra],
              const SizedBox(height: 14),
              NoticeCard(
                icon: Icons.verified_user_outlined,
                text: "Gapiring qurilmadan hec narsa yubormaydi: matn va ovoz faqat şu yerda qayta işlanadi.",
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 10,
                children: [
                  AppButton(
                    label: 'Qayta yuklaş',
                    icon: Icons.download,
                    variant: AppButtonVariant.ghost,
                    onPressed: () => launchUrlString(platform.url, mode: LaunchMode.externalApplication),
                  ),
                  AppButton(label: 'Tuşunarli', onPressed: () => Navigator.pop(context)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final int n;
  final String text;
  const _Step({required this.n, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
            child: Text('$n', style: AppText.body(12, weight: FontWeight.w700, color: Colors.white, height: 1)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body(14.5))),
        ],
      ),
    );
  }
}

class _CommandBox extends StatefulWidget {
  final String label;
  final String command;
  const _CommandBox({required this.label, required this.command});

  @override
  State<_CommandBox> createState() => _CommandBoxState();
}

class _CommandBoxState extends State<_CommandBox> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: AppText.body(13.5, color: AppColors.muted)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          decoration: BoxDecoration(
            color: const Color(0xFF15131F),
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(widget.command, style: AppText.mono(12.5, color: const Color(0xFFB9F6CA))),
              ),
              IconButton(
                tooltip: _copied ? 'Nusxalandi' : 'Nusxalaş',
                icon: Icon(_copied ? Icons.check : Icons.copy, size: 18, color: Colors.white70),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: widget.command));
                  if (mounted) setState(() => _copied = true);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
