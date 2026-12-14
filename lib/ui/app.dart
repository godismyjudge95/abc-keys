import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import '../audio/sound_board.dart';
import '../game/game.dart';
import '../game/letter.dart';
import '../game_controller.dart';
import '../keys.dart';
import '../platform/browser.dart';
import 'game_screen.dart';
import 'mode_button.dart';
import 'owl.dart';
import 'stage.dart';
import 'start_screen.dart';
import 'theme.dart';

class AbcKeysApp extends StatelessWidget {
  const AbcKeysApp({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'ABC Keys',
    color: Palette.skyTop,
    debugShowCheckedModeBanner: false,
    builder: (context, _) => const DecoratedBox(
      decoration: Palette.sky,
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w700, color: Palette.ink),
        child: _Root(),
      ),
    ),
  );
}

/// Loads the owl, the clips and the pictures with a progress bar, then runs the game.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  var _progress = 0.0;
  rive.File? _owl;
  GameController? _game;
  AppLifecycleListener? _lifecycle;
  final _focus = FocusNode();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_owl == null && _progress == 0) unawaited(_load());
  }

  Future<void> _load() async {
    _progress = 0.01;
    final pictures = Future.wait([
      for (final letter in Letter.values)
        precacheImage(AssetImage('assets/pictures/${letter.word.picture}.png'), context),
    ]);
    final owl = await Character.load();
    await pictures;
    final sounds = await SoundBoard.load(onProgress: (share) => setState(() => _progress = 0.1 + 0.9 * share));
    final game = await GameController.start(sounds);
    _lifecycle = AppLifecycleListener(onHide: game.onHidden, onShow: game.onShown);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    setState(() {
      _owl = owl;
      _game = game;
    });
    // Says the start screen's greeting. In a browser it waits for the first key or click, which unlocks the sound.
    game.onEvent(const Repeat());
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (leftToSystem(event.logicalKey)) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final shortcut = keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed;
    final gameEvent = gameEventFor(event, withShortcutModifier: shortcut);
    if (gameEvent != null) _game?.onEvent(gameEvent);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _game?.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final owl = _owl;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: LayoutBuilder(
        builder: (context, screen) {
          if (screen.maxWidth < screen.maxHeight) return const _TurnSideways();
          return Stack(
            children: [
              Stage(
                child: game == null || owl == null
                    ? _Loading(progress: _progress)
                    : ListenableBuilder(listenable: game, builder: (context, _) => _screen(game, owl)),
              ),
              if (Browser.available) ...[
                const Positioned(top: 6, right: 6, child: _FullScreenButton()),
                // Only on the start screen, where a grown-up picks the mode: a child at play cannot open tabs.
                if (game != null)
                  ListenableBuilder(
                    listenable: game,
                    builder: (context, _) => game.state.phase is Welcome
                        ? const Positioned(top: 6, left: 0, right: 0, child: Center(child: _AppLink()))
                        : const SizedBox.shrink(),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _screen(GameController game, rive.File owl) => game.state.phase is Welcome
      ? StartScreen(
          owl: owl,
          onModeChosen: (mode) => game.onEvent(ModeChosen(mode)),
          onOwlTapped: () => game.onEvent(const Repeat()),
        )
      : GameScreen(state: game.state, pulse: game.pulse, owl: owl, onEvent: game.onEvent);
}

class _Loading extends StatelessWidget {
  const _Loading({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 360,
      height: 28,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(14), boxShadow: [shadow(4)]),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress.clamp(0.04, 1),
        child: DecoratedBox(
          decoration: BoxDecoration(color: Palette.star, borderRadius: BorderRadius.circular(9)),
        ),
      ),
    ),
  );
}

class _TurnSideways extends StatelessWidget {
  const _TurnSideways();

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(dimension: 96, child: CustomPaint(painter: _TurnIcon())),
        SizedBox(height: 16),
        Label('Turn the screen sideways', size: 26, color: Palette.ink),
      ],
    ),
  );
}

/// A phone standing up, and an arrow that turns it on its side.
class _TurnIcon extends CustomPainter {
  const _TurnIcon();

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 64;
    final paint = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(RRect.fromLTRBR(14 * u, 8 * u, 36 * u, 50 * u, Radius.circular(4 * u)), paint);
    // A quarter turn clockwise, from the phone's top to its right side.
    canvas.drawArc(Rect.fromCircle(center: Offset(25 * u, 29 * u), radius: 30 * u), -1.25, 1.05, false, paint);
    canvas.drawPath(
      Path()
        ..moveTo(47 * u, 24 * u)
        ..lineTo(51 * u, 30 * u)
        ..lineTo(57 * u, 25 * u),
      paint,
    );
  }

  @override
  bool shouldRepaint(_TurnIcon old) => false;
}

/// Four corner marks, as in a video player's full screen button.
/// A link to the Android app's latest release.
class _AppLink extends StatelessWidget {
  const _AppLink();

  static const url = 'https://github.com/godismyjudge95/abc-keys/releases/latest';

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: 'Get the Android app',
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => Browser.open(url),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Palette.white.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox.square(dimension: 20, child: CustomPaint(painter: _DownloadIcon())),
              const SizedBox(width: 8),
              Label('Get the Android app', size: 18, color: Palette.ink.withValues(alpha: 0.8)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DownloadIcon extends CustomPainter {
  const _DownloadIcon();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Palette.ink.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    canvas.drawLine(Offset(w / 2, h * 0.1), Offset(w / 2, h * 0.62), paint);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.25, h * 0.4)
        ..lineTo(w / 2, h * 0.65)
        ..lineTo(w * 0.75, h * 0.4),
      paint,
    );
    canvas.drawLine(Offset(w * 0.15, h * 0.9), Offset(w * 0.85, h * 0.9), paint);
  }

  @override
  bool shouldRepaint(_DownloadIcon old) => false;
}

class _FullScreenButton extends StatelessWidget {
  const _FullScreenButton();

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: Browser.toggleFullScreen,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Palette.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const CustomPaint(painter: _CornersIcon()),
      ),
    ),
  );
}

class _CornersIcon extends CustomPainter {
  const _CornersIcon();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Palette.ink.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const inset = 12.0;
    const arm = 7.0;
    final r = size.width - inset;
    final b = size.height - inset;
    for (final (x, y, dx, dy) in [
      (inset, inset, 1.0, 1.0),
      (r, inset, -1.0, 1.0),
      (inset, b, 1.0, -1.0),
      (r, b, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * arm)
          ..lineTo(x, y)
          ..lineTo(x + dx * arm, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CornersIcon old) => false;
}
