import 'dart:math';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import '../audio/sound_board.dart';
import '../game/families.dart';
import '../game/game.dart';
import '../game/letter.dart';
import '../game/phonics.dart';
import '../game_controller.dart';
import '../input/key_gate.dart';
import '../keys.dart';
import '../platform/browser.dart';
import '../platform/new_build.dart';
import '../profiles/profiles.dart';
import '../update/updater.dart';
import '../update/updates.dart';
import 'game_screen.dart';
import 'grown_up_screen.dart';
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
  KeyGate? _keys;
  AppLifecycleListener? _lifecycle;
  final _focus = FocusNode();
  var _grownUp = false;
  final Updater? _updater = updaterForThisDevice();
  AppLifecycleListener? _updates;

  @override
  void initState() {
    super.initState();
    final updater = _updater;
    if (updater == null) return;
    unawaited(updater.check());
    // The updater asks GitHub at most once an hour, however often the app comes back.
    _updates = AppLifecycleListener(onShow: () => unawaited(updater.check()));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_owl == null && _progress == 0) unawaited(_load());
  }

  Future<void> _load() async {
    _progress = 0.01;
    final words = {
      for (final letter in Letter.values) ...[letter.word, letter.keyWord],
      for (final it in spellWords) it.word,
      for (final family in families) ...family.words,
    };
    final pictures = Future.wait([
      for (final word in words) precacheImage(AssetImage('assets/pictures/${word.picture}.png'), context),
      for (final avatar in Avatar.values) precacheImage(AssetImage('assets/pictures/${avatar.picture}.png'), context),
    ]);
    final owl = await Character.load();
    await pictures;
    final sounds = await SoundBoard.load(onProgress: (share) => setState(() => _progress = 0.1 + 0.9 * share));
    final game = await GameController.start(sounds);
    _lifecycle = AppLifecycleListener(onHide: game.onHidden, onShow: game.onShown);
    _keys = KeyGate(game.onEvent);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    setState(() {
      _owl = owl;
      _game = game;
    });
    NewBuild.watch(idle: () => game.state.phase is Welcome && !_grownUp);
    // Says the start screen's greeting. In a browser it waits for the first key or click, which unlocks the sound.
    game.onEvent(const Repeat());
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (leftToSystem(event.logicalKey)) return KeyEventResult.ignored;
    if (_grownUp) return KeyEventResult.handled;
    final keyboard = HardwareKeyboard.instance;
    final shortcut = keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed;
    final gameEvent = gameEventFor(event, withShortcutModifier: shortcut);
    if (gameEvent != null) _keys?.press(gameEvent);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _updates?.dispose();
    _updater?.dispose();
    _keys?.dispose();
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
                    : _grownUp
                    ? GrownUpScreen(game: game, updater: _updater, onClose: () => setState(() => _grownUp = false))
                    : ListenableBuilder(
                        listenable: Listenable.merge([game, ?_updater]),
                        builder: (context, _) => _screen(game, owl),
                      ),
              ),
              if (Browser.available) ...[
                const Positioned(top: 6, right: 6, child: _FullScreenButton()),
                // Only on the start screen, where a grown-up picks the mode: a child at play cannot open tabs.
                if (game != null)
                  ListenableBuilder(
                    listenable: game,
                    builder: (context, _) => game.state.phase is Welcome && !_grownUp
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
          onGrownUp: () => setState(() => _grownUp = true),
          updateAvailable: _updater?.available != null,
        )
      : GameScreen(
          state: game.state,
          pulse: game.pulse,
          owl: owl,
          onEvent: game.onEvent,
          profiles: game.profiles,
          learner: game.learner,
          onLearnerChosen: game.chooseLearner,
        );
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
/// Downloads the latest release's APK. tools/release-android.sh keeps its file name the same in every release. It looks
/// like a store badge, black with a thin grey border, without Google Play's marks: the app is not on Google Play.
class _AppLink extends StatelessWidget {
  const _AppLink();

  static const url = 'https://github.com/godismyjudge95/abc-keys/releases/latest/download/abc-keys.apk';

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: 'Download for Android',
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => Browser.open(url),
        child: Container(
          height: 48,
          padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
          decoration: BoxDecoration(
            color: const Color(0xFF000000),
            border: Border.all(color: const Color(0xFFA6A6A6), width: 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 32, height: 22, child: CustomPaint(painter: _AndroidHead())),
              SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Label('DOWNLOAD FOR', size: 10, color: Palette.white),
                  SizedBox(height: 3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Label('Android', size: 21, color: Palette.white),
                      Label('™', size: 9, color: Palette.white),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The Android robot's head, in its official green. The Android robot is reproduced or modified from work created and
/// shared by Google and used according to terms described in the Creative Commons 3.0 Attribution License.
class _AndroidHead extends CustomPainter {
  const _AndroidHead();

  static const green = Color(0xFF34A853);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 * 0.86;
    final center = Offset(size.width / 2, size.height);
    final fill = Paint()..color = green;
    canvas.drawArc(Rect.fromCircle(center: center, radius: r), pi, pi, true, fill);
    final antenna = Paint()
      ..color = green
      ..strokeWidth = size.width * 0.06
      ..strokeCap = StrokeCap.round;
    for (final angle in [pi * 0.70, pi * 0.30]) {
      final along = Offset(cos(angle), -sin(angle));
      canvas.drawLine(center + along * (r * 0.8), center + along * (r * 1.28), antenna);
    }
    final eye = Paint()..color = const Color(0xFF000000);
    for (final x in [-0.42, 0.42]) {
      canvas.drawCircle(center + Offset(r * x, -r * 0.45), r * 0.1, eye);
    }
  }

  @override
  bool shouldRepaint(_AndroidHead old) => false;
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
