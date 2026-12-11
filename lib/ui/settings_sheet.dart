import 'package:flutter/material.dart';

import '../core/audio.dart';
import '../core/progress.dart';
import 'common.dart';

Future<void> showSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x80100A2E),
    isScrollControlled: true,
    builder: (_) => const _SettingsSheet(),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet();
  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  Progress get p => Progress.instance;

  Widget _row(IconData icon, String title, String sub, bool value, void Function(bool) onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: const Color(0xFFF2EFFF), borderRadius: BorderRadius.circular(13)),
          child: Icon(icon, color: const Color(0xFF6A4CFF), size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: display(17, color: kInk)),
            Text(sub, style: label(12.5, color: kInkSoft, weight: FontWeight.w600)),
          ]),
        ),
        Switch(
          value: value,
          onChanged: (v) {
            Audio.click();
            setState(() => onChanged(v));
          },
          thumbColor: WidgetStateProperty.resolveWith(
              (s) => Colors.white),
          trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? const Color(0xFF2ED47A) : const Color(0xFFDAD6EA)),
          trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(22, 14, 22, 18 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        color: Colors.white,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: const Color(0xFFDAD6EA), borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 18),
        Text('Settings', style: display(26, color: kInk), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        _row(Icons.music_note_rounded, 'Music', 'Ambient score, generated live', p.music, (v) {
          p.setFlag('music', v);
          Audio.setMusic(v);
        }),
        _row(Icons.graphic_eq_rounded, 'Sound effects', 'Glass, pours and chimes', p.sound, (v) => p.setFlag('sound', v)),
        _row(Icons.vibration_rounded, 'Haptics', 'Feel every pour', p.haptics, (v) => p.setFlag('haptics', v)),
        _row(Icons.visibility_rounded, 'Colour symbols', 'Shapes on every liquid (colour-blind friendly)', p.symbols, (v) => p.setFlag('symbols', v)),
        _row(Icons.auto_awesome_rounded, 'Full effects', 'Turn off to save battery on older phones', p.highQuality, (v) => p.setFlag('hq', v)),
        const SizedBox(height: 14),
        TextButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                backgroundColor: Colors.white,
                title: Text('Reset progress?', style: display(21, color: kInk)),
                content: Text('All stars, levels and lumens will be cleared.', style: label(14, color: kInkSoft, weight: FontWeight.w600)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: label(14, color: kInkSoft))),
                  TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Reset', style: label(14, color: const Color(0xFFFF3D6E)))),
                ],
              ),
            );
            if (ok == true) {
              await p.reset();
              if (context.mounted) Navigator.pop(context);
            }
          },
          child: Text('Reset progress', style: label(13.5, color: const Color(0xFFFF3D6E), weight: FontWeight.w800)),
        ),
        const SizedBox(height: 4),
        Text('Built by Mitul Gelani', textAlign: TextAlign.center, style: label(12, color: kInkSoft, weight: FontWeight.w600)),
      ]),
    );
  }
}
