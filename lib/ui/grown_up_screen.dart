import 'package:flutter/widgets.dart';

import '../game/phonics.dart';
import '../game/progress.dart';
import '../game_controller.dart';
import '../profiles/profiles.dart';
import '../update/release.dart';
import '../update/updater.dart';
import 'mode_button.dart';
import 'theme.dart';

const _known = Color(0xFF3FB950);
const _faint = Color(0x403B2E5A);
const _danger = Color(0xFFFF5A5F);

/// For the grown-up: each child's level and progress, adding or removing a child, and the update when one is out.
/// Letter keys do not reach the game while it shows; the app sees to that.
class GrownUpScreen extends StatelessWidget {
  const GrownUpScreen({super.key, required this.game, required this.updater, required this.onClose});

  final GameController game;
  final Updater? updater;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([game, ?updater]),
    builder: (context, _) {
      final release = updater?.available;
      final used = game.profiles.map((it) => it.avatar).toSet();
      final free = Avatar.values.where((it) => !used.contains(it)).toList();
      return Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        decoration: BoxDecoration(
          color: Palette.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [shadow(10)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Label('Grown-ups', size: 24, color: Palette.ink),
                const SizedBox(width: 16),
                const Expanded(child: _Legend()),
                _Button('Done', color: Palette.ink, onTap: onClose),
              ],
            ),
            const SizedBox(height: 10),
            if (release != null) _UpdateRow(updater!, release),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (game.profiles.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Label(
                          'No children yet. Sounds, Spell, Words and Families add one.',
                          size: 16,
                          color: _faint,
                        ),
                      ),
                    for (final profile in game.profiles)
                      _ChildRow(key: ValueKey(profile.id), game: game, profile: profile),
                    if (free.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Label('Add a child:', size: 16, color: Palette.ink),
                          const SizedBox(width: 10),
                          for (final avatar in free)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _Tap(
                                onTap: () => game.addProfile(avatar),
                                child: SizedBox.square(dimension: 40, child: AvatarPicture(avatar)),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Says a newer version is out, and downloads and installs it on a tap.
class _UpdateRow extends StatelessWidget {
  const _UpdateRow(this.updater, this.release);

  final Updater updater;
  final Release release;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: Palette.star.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(16)),
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Label(
              switch (updater.step) {
                UpdateStep.idle => 'ABC Keys ${release.version} is ready.',
                UpdateStep.downloading => 'Downloading ABC Keys ${release.version}',
                UpdateStep.needsPermission => 'Turn on "Allow from this source" for ABC Keys, then tap Update again.',
                UpdateStep.failed => 'The download did not finish. Check the Wi-Fi and try again.',
              },
              size: 16,
              color: Palette.ink,
            ),
          ),
        ),
        const SizedBox(width: 12),
        if (updater.step == UpdateStep.downloading)
          _Progress(updater.progress)
        else
          _Button('Update to ${release.version}', color: Palette.ink, onTap: updater.install),
      ],
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress(this.share);

  final double share;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 160,
        height: 16,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(8)),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: share.clamp(0.04, 1),
          child: DecoratedBox(
            decoration: BoxDecoration(color: Palette.ink, borderRadius: BorderRadius.circular(5)),
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(width: 44, child: Label('${(share * 100).round()}%', size: 16, color: Palette.ink)),
    ],
  );
}

class _ChildRow extends StatefulWidget {
  const _ChildRow({super.key, required this.game, required this.profile});

  final GameController game;
  final Profile profile;

  @override
  State<_ChildRow> createState() => _ChildRowState();
}

class _ChildRowState extends State<_ChildRow> {
  var _confirming = false;

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final profile = widget.profile;
    final progress = game.progressOf(profile);
    final unit = progress.unit;
    final words = ItemKind.word.items.where((it) => progress.stageOf(it) == ItemStage.mastered).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Palette.skyTop.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          SizedBox.square(dimension: 64, child: AvatarPicture(profile.avatar)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Button(
                      '-',
                      color: Palette.ink,
                      // The level cannot go below what the child opened by playing.
                      onTap: progress.manualUnit > progress.autoUnit
                          ? () => game.setUnit(profile, progress.manualUnit - 1)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    SizedBox(width: 74, child: Label('Level $unit', size: 18, color: Palette.ink)),
                    const SizedBox(width: 8),
                    _Button(
                      '+',
                      color: Palette.ink,
                      onTap: unit < lastUnit ? () => game.setUnit(profile, unit + 1) : null,
                    ),
                    const SizedBox(width: 12),
                    Label(
                      unit == lastUnit ? 'blend words' : unitSpellings[unit - 1].join(' '),
                      size: 18,
                      color: Palette.ink.withValues(alpha: 0.7),
                    ),
                    const Spacer(),
                    Label('$words ${words == 1 ? 'word' : 'words'} known', size: 16, color: Palette.ink),
                  ],
                ),
                const SizedBox(height: 8),
                // 30 chips are wider than the row, so they shrink to fit it.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      for (final grapheme in soundGraphemes)
                        Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: _LetterChip(grapheme.text, progress.stageOf(SoundItem(grapheme))),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: _confirming
                ? Column(
                    children: [
                      const Label('Remove?', size: 14, color: Palette.ink),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Button('Yes', color: _danger, onTap: () => game.removeProfile(profile)),
                          const SizedBox(width: 6),
                          _Button('No', color: Palette.ink, onTap: () => setState(() => _confirming = false)),
                        ],
                      ),
                    ],
                  )
                : Center(
                    child: _Button('Remove', color: _danger, onTap: () => setState(() => _confirming = true)),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LetterChip extends StatelessWidget {
  const _LetterChip(this.text, this.stage);

  final String text;
  final ItemStage stage;

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: switch (stage) {
        ItemStage.notSeen => Palette.white,
        ItemStage.learning => Palette.star,
        ItemStage.mastered => _known,
      },
      borderRadius: BorderRadius.circular(5),
      border: stage == ItemStage.notSeen ? Border.all(color: _faint) : null,
    ),
    child: Label(text, size: 14, color: stage == ItemStage.mastered ? Palette.white : Palette.ink),
  );
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _LetterChip('', ItemStage.notSeen),
      SizedBox(width: 4),
      Label('not seen', size: 13, color: Palette.ink),
      SizedBox(width: 12),
      _LetterChip('', ItemStage.learning),
      SizedBox(width: 4),
      Label('learning', size: 13, color: Palette.ink),
      SizedBox(width: 12),
      _LetterChip('', ItemStage.mastered),
      SizedBox(width: 4),
      Label('known', size: 13, color: Palette.ink),
    ],
  );
}

/// A rounded outlined button. With no [onTap] it is faint and does nothing.
class _Button extends StatelessWidget {
  const _Button(this.text, {required this.color, required this.onTap});

  final String text;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ink = onTap == null ? color.withValues(alpha: 0.25) : color;
    return _Tap(
      onTap: onTap,
      child: Container(
        height: 32,
        constraints: const BoxConstraints(minWidth: 32),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Palette.white,
          border: Border.all(color: ink, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Label(text, size: 16, color: ink),
      ),
    );
  }
}

class _Tap extends StatelessWidget {
  const _Tap({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
    child: GestureDetector(onTap: onTap, child: child),
  );
}
