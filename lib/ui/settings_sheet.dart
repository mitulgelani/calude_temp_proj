import 'package:flutter/material.dart';

import '../core/audio.dart';
import '../core/progress.dart';
import 'common.dart';

Future<void> showSettings(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Settings',
    barrierColor: const Color(0xB3040312),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, __, ___) => const _SettingsPanel(),
    transitionBuilder: (_, a, __, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
    ),
  );
}

class _SettingsPanel extends StatefulWidget {
  const _SettingsPanel();
  @override
  State<_SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<_SettingsPanel> {
  Progress get p => Progress.instance;

  Widget _bigToggle(String title, IconData icon, bool on, void Function(bool) set) => Column(mainAxisSize: MainAxisSize.min, children: [
        GameText(title, size: 22),
        const SizedBox(height: 8),
        IconTile(
          icon: icon,
          size: 72,
          candy: on ? Candy.green : Candy.navy,
          onTap: () => setState(() => set(!on)),
        ),
      ]);

  Widget _row(String title, bool on, void Function(bool) set) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: GameText(title, size: 20))),
          CandySwitch(value: on, onChanged: (v) => setState(() => set(v))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: w - 32 > 400 ? 400 : w - 32,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: GoldPanel(
                radius: 36,
                padding: const EdgeInsets.fromLTRB(16, 58, 16, 18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Well(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 18),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      _bigToggle('Sound', Icons.volume_up_rounded, p.sound, (v) => p.setFlag('sound', v)),
                      _bigToggle('Haptic', Icons.vibration_rounded, p.haptics, (v) => p.setFlag('haptics', v)),
                      _bigToggle('Music', Icons.music_note_rounded, p.music, (v) {
                        p.setFlag('music', v);
                        Audio.setMusic(v);
                      }),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Well(
                    padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
                    child: Column(children: [
                      _row('Colour symbols', p.symbols, (v) => p.setFlag('symbols', v)),
                      _row('Full effects', p.highQuality, (v) => p.setFlag('hq', v)),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: 240,
                    child: CandyButton(
                      candy: Candy.orange,
                      radius: 24,
                      lip: 6,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      onTap: _confirmReset,
                      child: Center(child: GameText('Reset progress', size: 22, outline: candyOutline(Candy.orange))),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Built by Mitul Gelani', style: label(13, color: const Color(0xFFD9CCFF))),
                ]),
              ),
            ),
            const HeaderTab('Settings', size: 34),
            Positioned(right: -6, top: 30, child: CloseButtonCandy(onTap: () => Navigator.pop(context))),
          ]),
        ),
      ),
    );
  }

  Future<void> _confirmReset() async {
    final ok = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Reset',
      barrierColor: const Color(0x99040312),
      pageBuilder: (c, __, ___) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: 320,
            child: GoldPanel(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const GameText('Reset progress?', size: 28),
                const SizedBox(height: 6),
                Text('All stars, levels and gems will be cleared.', textAlign: TextAlign.center, style: label(15, color: const Color(0xFFE3DAFF))),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: CandyButton(
                      candy: Candy.blue,
                      radius: 18,
                      lip: 5,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      onTap: () => Navigator.pop(c, false),
                      child: Center(child: GameText('Cancel', size: 20, outline: candyOutline(Candy.blue))),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CandyButton(
                      candy: Candy.red,
                      radius: 18,
                      lip: 5,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      onTap: () => Navigator.pop(c, true),
                      child: Center(child: GameText('Reset', size: 20, outline: candyOutline(Candy.red))),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
    if (ok == true) {
      await p.reset();
      if (mounted) Navigator.pop(context);
    }
  }
}
