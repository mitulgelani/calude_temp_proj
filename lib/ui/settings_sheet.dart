import 'package:flutter/material.dart';

import '../core/audio.dart';
import '../core/progress.dart';
import 'common.dart';

Future<void> showSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x99000000),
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
        Icon(icon, color: kGold, size: 22),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: label(15, spacing: 0.6)),
            Text(sub, style: label(11.5, color: kTextDim, spacing: 0.2, weight: FontWeight.w400)),
          ]),
        ),
        Switch(
          value: value,
          onChanged: (v) {
            Audio.click();
            setState(() => onChanged(v));
          },
          thumbColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? const Color(0xFF2A1A05) : const Color(0xFFBFB8DD)),
          trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? kGold : const Color(0x26FFFFFF)),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF2181430), Color(0xF20A0816)]),
        border: Border(top: BorderSide(color: Color(0x40FFE3A3))),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 18),
        Text('SETTINGS', style: display(20, spacing: 6), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        _row(Icons.music_note_rounded, 'Music', 'Ambient score, generated live', p.music, (v) {
          p.setFlag('music', v);
          Audio.setMusic(v);
        }),
        _row(Icons.graphic_eq_rounded, 'Sound effects', 'Glass, pours and chimes', p.sound, (v) => p.setFlag('sound', v)),
        _row(Icons.vibration_rounded, 'Haptics', 'Feel every pour', p.haptics, (v) => p.setFlag('haptics', v)),
        _row(Icons.visibility_rounded, 'Colour symbols', 'Shapes on every liquid (colour-blind friendly)', p.symbols, (v) => p.setFlag('symbols', v)),
        _row(Icons.auto_awesome_rounded, 'Cinematic graphics', 'Turn off to save battery on older phones', p.highQuality, (v) => p.setFlag('hq', v)),
        const SizedBox(height: 14),
        TextButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                backgroundColor: const Color(0xFF15122A),
                title: Text('Reset progress?', style: label(17)),
                content: Text('All stars, levels and lumens will be cleared.', style: label(13, color: kTextDim, weight: FontWeight.w400)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: label(13, color: kTextDim))),
                  TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Reset', style: label(13, color: const Color(0xFFFF7A90)))),
                ],
              ),
            );
            if (ok == true) {
              await p.reset();
              if (context.mounted) Navigator.pop(context);
            }
          },
          child: Text('Reset progress', style: label(12.5, color: const Color(0x99FF9AAA), weight: FontWeight.w500)),
        ),
        const SizedBox(height: 4),
        Text('Built by Mitul Gelani', textAlign: TextAlign.center, style: label(11, color: const Color(0x73FFFFFF), weight: FontWeight.w400)),
      ]),
    );
  }
}
