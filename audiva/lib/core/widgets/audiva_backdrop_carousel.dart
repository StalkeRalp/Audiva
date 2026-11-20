import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class AudivaBackdropSlide {
  const AudivaBackdropSlide.image(this.asset) : video = false;
  const AudivaBackdropSlide.video(this.asset) : video = true;
  final String asset;
  final bool video;
}

/// Full-bleed, muted video/photo carousel shared by Home and Discover.
class AudivaBackdropCarousel extends StatefulWidget {
  const AudivaBackdropCarousel({
    super.key,
    required this.slides,
    required this.active,
    this.firstPhotoIndex = 0,
    this.interval = const Duration(seconds: 7),
    this.photoOnlyIndicators = false,
  });

  final List<AudivaBackdropSlide> slides;
  final bool active;
  final int firstPhotoIndex;
  final Duration interval;
  final bool photoOnlyIndicators;

  @override
  State<AudivaBackdropCarousel> createState() => _AudivaBackdropCarouselState();
}

class _AudivaBackdropCarouselState extends State<AudivaBackdropCarousel>
    with WidgetsBindingObserver {
  int _index = 0;
  VideoPlayerController? _video;
  Timer? _timer;
  bool _advanceHandled = false;

  bool get _canPlay =>
      widget.active &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activateSlide();
  }

  @override
  void didUpdateWidget(covariant AudivaBackdropCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      if (widget.active) {
        _activateSlide();
      } else {
        _timer?.cancel();
        _video?.pause();
      }
    }
    if (oldWidget.slides != widget.slides && _index >= widget.slides.length) {
      _index = 0;
      _activateSlide();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _timer?.cancel();
      _video?.pause();
    } else if (widget.active) {
      _syncPlayback();
      if (_video == null) _activateSlide();
      if (_video != null) {
        _timer ??= Timer(const Duration(seconds: 14), _advance);
      }
    }
  }

  void _syncPlayback() {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized) return;
    if (_canPlay) {
      controller.play();
    } else {
      controller.pause();
    }
  }

  void _activateSlide() {
    _timer?.cancel();
    _video?.removeListener(_onVideoTick);
    _video?.dispose();
    _video = null;
    _advanceHandled = false;
    if (widget.slides.isEmpty) return;
    final slide = widget.slides[_index % widget.slides.length];
    if (!_canPlay) return;
    if (slide.video) {
      final controller = VideoPlayerController.asset(
        slide.asset,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _video = controller;
      controller.addListener(_onVideoTick);
      controller
          .initialize()
          .then((_) async {
            if (!mounted || !identical(_video, controller)) return;
            await controller.setVolume(0);
            await controller.setLooping(false);
            if (_canPlay) await controller.play();
            if (mounted) setState(() {});
          })
          .catchError((Object _) {
            if (mounted && identical(_video, controller)) _scheduleAdvance();
          });
      // A broken/unsupported clip should not stall the carousel.
      _timer = Timer(const Duration(seconds: 14), _advance);
    } else {
      _timer = Timer(widget.interval, _advance);
    }
  }

  void _onVideoTick() {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized) return;
    final duration = controller.value.duration;
    if (!_advanceHandled &&
        duration > Duration.zero &&
        controller.value.position >=
            duration - const Duration(milliseconds: 250)) {
      _advanceHandled = true;
      _advance();
    }
  }

  void _scheduleAdvance() {
    _timer?.cancel();
    if (_canPlay) _timer = Timer(widget.interval, _advance);
  }

  void _advance() {
    if (!mounted || widget.slides.isEmpty) return;
    setState(() => _index = (_index + 1) % widget.slides.length);
    _activateSlide();
  }

  void _goToPhoto(int photoIndex) {
    final imageIndices = <int>[];
    for (var i = 0; i < widget.slides.length; i++) {
      if (!widget.slides[i].video) imageIndices.add(i);
    }
    if (imageIndices.isEmpty) return;
    final target = imageIndices[photoIndex % imageIndices.length];
    setState(() => _index = target);
    _activateSlide();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.slides.isEmpty) return const SizedBox.shrink();
    final slide = widget.slides[_index % widget.slides.length];
    final video = _video;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 850),
          child: slide.video && video != null && video.value.isInitialized
              ? SizedBox.expand(
                  key: ValueKey(slide.asset),
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: video.value.size.width,
                      height: video.value.size.height,
                      child: VideoPlayer(video),
                    ),
                  ),
                )
              : Image.asset(
                  slide.video
                      ? 'assets/images/hero-recommandation.jpg'
                      : slide.asset,
                  key: ValueKey(
                    slide.video ? 'fallback-${slide.asset}' : slide.asset,
                  ),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: Color(0xff101b32)),
                ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xee06101f), Color(0xa806101f), Color(0x3006101f)],
              stops: [0, .55, 1],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0x9906101f), Colors.transparent],
              stops: [0, .55],
            ),
          ),
        ),
        if (widget.photoOnlyIndicators && widget.slides.any((s) => !s.video))
          Positioned(
            right: 18,
            bottom: 17,
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  GestureDetector(
                    onTap: () => _goToPhoto(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.only(left: 6),
                      width: !slide.video && _photoIndex == i ? 23 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: !slide.video && _photoIndex == i
                            ? const Color(0xff76eee9)
                            : Colors.white54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  int get _photoIndex {
    var index = 0;
    for (var i = 0; i < _index; i++) {
      if (!widget.slides[i].video) index++;
    }
    return index % 3;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _video?.removeListener(_onVideoTick);
    _video?.dispose();
    super.dispose();
  }
}
