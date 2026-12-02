import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../core/splash_policy.dart';
import '../../../core/theme.dart';
import 'painted_splash.dart';

/// The first three seconds of the app: the basket fills, the light gathers, and it resolves
/// into the mark.
///
/// The sequence is a rendered file (assets/splash/intro.mp4), played by the platform's own
/// video decoder. That decoder is hardware, which is the whole reason for choosing it: the
/// frames cost the CPU nothing, so the launch animation never competes with the work the app
/// is doing behind it - reading the stored session, asking the server who the customer is. An
/// animated WebP of the same thing is decoded in software, frame by frame, on the very thread
/// that is trying to start the shop.
///
/// The file is authored at 1080x2340 with every frame carrying its own background out to the
/// edges, so it fills a phone with nothing added around it. An earlier version put a square
/// animation between two fixed green bands, and because the render's background brightens and
/// dims as it plays, those bands drew a rectangle around it on every frame.
///
/// If the file will not decode - an unusual codec, a half-written install - [PaintedSplash]
/// takes over and draws the same idea. A customer sees a launch animation either way.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onFinished,
    this.mode = SplashMode.full,
  });

  /// Whether this start gets the whole sequence or just the mark - see [SplashStore].
  final SplashMode mode;

  /// Called once, when the animation is over. The app decides what to show next: the shop for
  /// somebody already signed in, the sign-in screen otherwise.
  final VoidCallback onFinished;

  /// What the file lasts, plus a breath on the final frame. Used as a safety net: if the
  /// player never reports the end - a device that stalls, a decoder that gives up quietly -
  /// the app must still open.
  static const duration = Duration(milliseconds: 3400);

  /// How long the mark is held on a start that does not get the full sequence. Long enough
  /// to register as the shop opening, short enough that nobody waits for it.
  static const briefDuration = Duration(milliseconds: 700);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  VideoPlayerController? _player;
  Timer? _safetyNet;
  bool _painted = false;
  bool _announced = false;

  /// How long the player gets to be ready before the drawn version takes over. A decoder
  /// that is going to work is ready in a few hundred milliseconds; one that is going to hang
  /// hangs forever, and the shop cannot wait behind it.
  static const _patience = Duration(seconds: 2);

  @override
  void initState() {
    super.initState();
    // Armed before anything else, and never cancelled on the way: whatever the player does -
    // fails, stalls, reports nothing - the app opens. An earlier version started this timer
    // after initialise() returned, so a decoder that hung took the whole launch with it.
    _safetyNet = Timer(
      widget.mode == SplashMode.brief
          ? SplashScreen.briefDuration
          : SplashScreen.duration + const Duration(seconds: 1),
      _finish,
    );
    unawaited(_start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Somebody who has asked their phone to stop animating things is not asking for a three
    // second launch. The drawn version honours that setting by holding the finished mark.
    if (MediaQuery.disableAnimationsOf(context) && !_painted) {
      setState(() => _painted = true);
    }
  }

  Future<void> _start() async {
    // Not the first start of the day: the mark, held for a moment, and into the shop.
    if (widget.mode == SplashMode.brief || _painted) return;
    final player = VideoPlayerController.asset('assets/splash/intro.mp4');
    try {
      await player.initialize().timeout(_patience);
      // Silent by design: an app that makes a noise when it opens is an app people open less.
      await player.setVolume(0);
      await player.play();
    } on Object {
      // Letting go of a player that never started can fail too - on a platform with no video
      // support at all, every call down the channel throws. Swallow that separately, or it
      // escapes this catch and the fallback below is never reached, leaving a blank screen.
      unawaited(player.dispose().catchError((Object _) {}));
      if (mounted) setState(() => _painted = true);
      return;
    }

    player.addListener(_watch);
    if (!mounted) {
      await player.dispose();
      return;
    }
    setState(() => _player = player);
  }

  /// End on the last frame rather than on a timer, so the hand-over to the shop lands where
  /// the animation does on a slow device as well as a fast one.
  void _watch() {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    final total = player.value.duration;
    if (total > Duration.zero &&
        player.value.position >= total - const Duration(milliseconds: 80)) {
      _finish();
    }
  }

  void _finish() {
    if (_announced) return;
    _announced = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _safetyNet?.cancel();
    _player?.removeListener(_watch);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == SplashMode.brief) return const _MarkOnly();
    if (_painted) return PaintedSplash(onFinished: widget.onFinished);

    final player = _player;

    // White clock and battery for the length of the animation: the phone's own icons are
    // dark by default, and dark on this green is unreadable. The region restores whatever the
    // screen underneath asks for the moment the splash goes.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        // The green the file opens on, so the moment before the first frame arrives is not a
        // black rectangle. The Android window behind it is painted the same value.
        backgroundColor: AppTheme.splashTop,
        body: Semantics(
          label: 'Market Food',
          child: SizedBox.expand(
            child: player == null
                ? const SizedBox.shrink()
                : FittedBox(
                    // The file is already the shape of a phone, so on anything close to 19.5:9
                    // this neither crops nor letterboxes; on a squarer screen it crops the top
                    // and bottom, where there is nothing but background.
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: player.value.size.width,
                      height: player.value.size.height,
                      child: VideoPlayer(player),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// What every start after the first of the day opens on: the mark, fading up on the same
/// green the full animation uses, gone in well under a second.
class _MarkOnly extends StatelessWidget {
  const _MarkOnly();

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
    child: Scaffold(
      backgroundColor: AppTheme.splashTop,
      body: Semantics(
        label: 'Market Food',
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOut,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
            ),
            child: Image.asset(
              'assets/icon/logo_full.png',
              width: MediaQuery.sizeOf(context).width * 0.38,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      ),
    ),
  );
}
