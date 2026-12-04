import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/brand_colors.dart';
import '../../../../core/theme/typography.dart';

/// Plays a product clip inline, in the same slot its poster used to occupy.
///
/// The listing used to paint a still poster with a play badge and nothing else,
/// so a video the owner uploaded could never be watched. This widget keeps that
/// poster as the first frame and builds a real `video_player`/Chewie pair on the
/// first tap: controls, scrubber, mute and fullscreen, with the stream opened
/// only when the shopper asks for it.
class ProductVideoPlayer extends StatefulWidget {
  const ProductVideoPlayer({
    super.key,
    required this.url,
    this.posterUrl,
    this.label,
  });

  /// Public storage URL of the clip itself.
  final String url;

  /// Optional poster frame uploaded beside the clip.
  final String? posterUrl;

  /// Accessibility label, e.g. "Play the video for Damascus Sofa".
  final String? label;

  @override
  State<ProductVideoPlayer> createState() => _ProductVideoPlayerState();
}

class _ProductVideoPlayerState extends State<ProductVideoPlayer> {
  VideoPlayerController? _video;
  ChewieController? _chewie;
  double _aspectRatio = 4 / 3;
  bool _opening = false;
  bool _failed = false;

  @override
  void didUpdateWidget(ProductVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _tearDown();
      _failed = false;
      _opening = false;
      _aspectRatio = 4 / 3;
    }
  }

  @override
  void dispose() {
    _tearDown();
    super.dispose();
  }

  /// Chewie owns the video controller it is given, so the two are disposed
  /// together; a controller still initialising on its own is disposed alone.
  void _tearDown() {
    final ChewieController? chewie = _chewie;
    final VideoPlayerController? video = _video;
    _chewie = null;
    _video = null;
    if (chewie != null) {
      chewie.dispose();
    } else if (video != null) {
      video.dispose();
    }
  }

  Future<void> _start() async {
    if (_opening || _chewie != null) return;
    setState(() {
      _opening = true;
      _failed = false;
    });

    final VideoPlayerController video = VideoPlayerController.networkUrl(
      Uri.parse(widget.url),
    );
    _video = video;

    try {
      await video.initialize();
      if (!mounted || !identical(_video, video)) {
        await video.dispose();
        return;
      }
      final double ratio = video.value.aspectRatio;
      final ChewieController chewie = ChewieController(
        videoPlayerController: video,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        allowPlaybackSpeedChanging: false,
        aspectRatio: ratio > 0 ? ratio : 16 / 9,
        materialProgressColors: ChewieProgressColors(
          playedColor: BrandColors.gold,
          handleColor: BrandColors.gold,
          bufferedColor: BrandColors.goldHairline,
          backgroundColor: Colors.white.withValues(alpha: 0.24),
        ),
        errorBuilder: (BuildContext context, String message) =>
            const _Failure(),
      );
      if (!mounted) {
        chewie.dispose();
        return;
      }
      setState(() {
        _chewie = chewie;
        _video = video;
        _aspectRatio = ratio > 0 ? ratio : 16 / 9;
        _opening = false;
      });
    } on Object {
      if (!mounted) {
        await video.dispose();
        return;
      }
      _video = null;
      await video.dispose();
      setState(() {
        _opening = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ChewieController? chewie = _chewie;
    final String? label = widget.label;

    return Semantics(
      label: label,
      button: chewie == null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: ColoredBox(
            color: Colors.black,
            child: chewie == null
                ? _poster(context)
                : Center(
                    child: AspectRatio(
                      aspectRatio: _aspectRatio,
                      child: Chewie(controller: chewie),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// The poster frame with the one action that starts playback, or the failure
  /// state with a retry, so a bad URL never leaves a silent black rectangle.
  Widget _poster(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? poster = widget.posterUrl;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (poster != null)
          CachedNetworkImage(
            imageUrl: poster,
            fit: BoxFit.cover,
            errorWidget: (_, __, ___) => const ColoredBox(color: Colors.black),
          )
        else
          const ColoredBox(color: Colors.black),
        ColoredBox(color: Colors.black.withValues(alpha: 0.28)),
        Center(
          child: _opening
              ? const SizedBox(
                  height: 34,
                  width: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: BrandColors.gold,
                  ),
                )
              : IconButton.filled(
                  onPressed: _start,
                  iconSize: 34,
                  tooltip: l10n.a11yVideoThumbnail(widget.label ?? ''),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.55),
                    foregroundColor: BrandColors.ivory,
                    side: const BorderSide(color: BrandColors.gold, width: 1.4),
                    padding: const EdgeInsets.all(14),
                  ),
                  icon: Icon(
                    _failed ? Icons.refresh_rounded : Icons.play_arrow_rounded,
                  ),
                ),
        ),
        if (_failed)
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 12,
            child: Text(
              l10n.actionRetry,
              textAlign: TextAlign.center,
              style: BrandTypography.bodySmall.copyWith(
                color: BrandColors.ivory,
              ),
            ),
          ),
      ],
    );
  }
}

/// Shown by Chewie when the stream cannot be decoded.
class _Failure extends StatelessWidget {
  const _Failure();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        Icons.videocam_off_outlined,
        size: 38,
        color: BrandColors.ivory.withValues(alpha: 0.7),
      ),
    );
  }
}
