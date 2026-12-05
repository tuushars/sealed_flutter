import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';
import 'package:pdfx/pdfx.dart';
import 'package:video_player/video_player.dart';

import '../services/playback_file.dart';
import '../services/vault_repository.dart';
import '../store/vault_item.dart';
import 'vault_chrome.dart';

class VaultPreview extends StatefulWidget {
  const VaultPreview({super.key, required this.item, required this.repository});

  final VaultItem item;
  final VaultRepository repository;

  @override
  State<VaultPreview> createState() => _VaultPreviewState();
}

class _VaultPreviewState extends State<VaultPreview> {
  int _attempt = 0;

  @override
  Widget build(BuildContext context) => _PreviewAttempt(
    key: ValueKey((widget.item.id, _attempt)),
    item: widget.item,
    repository: widget.repository,
    onRetry: () => setState(() => _attempt++),
  );
}

class _PreviewAttempt extends StatefulWidget {
  const _PreviewAttempt({
    required super.key,
    required this.item,
    required this.repository,
    required this.onRetry,
  });

  final VaultItem item;
  final VaultRepository repository;
  final VoidCallback onRetry;

  @override
  State<_PreviewAttempt> createState() => _PreviewAttemptState();
}

class _PreviewAttemptState extends State<_PreviewAttempt> {
  MemoryImage? _photo;
  String? _text;
  PdfControllerPinch? _pdf;
  PdfDocument? _pdfDocument;
  VideoPlayerController? _video;
  File? _file;
  bool _failed = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        final video = _video;
        if (video != null && video.value.isInitialized) {
          unawaited(video.pause().onError((_, _) {}));
        }
      },
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final bytes = await widget.repository.read(widget.item);
      if (!mounted) return;
      switch (widget.item.kind) {
        case VaultKind.photo:
          _photo = MemoryImage(bytes);
        case VaultKind.video:
          await _openVideo(bytes);
        case VaultKind.document:
          if (widget.item.extension == 'pdf') {
            await _openPdf(bytes);
          } else {
            _text = utf8.decode(bytes, allowMalformed: true);
          }
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _openPdf(Uint8List bytes) async {
    final Future<PdfDocument> document;
    if (Platform.isAndroid) {
      final file = await PlaybackFile.write(bytes, 'pdf');
      if (!mounted) {
        await PlaybackFile.remove(file);
        return;
      }
      _file = file;
      document = PdfDocument.openFile(file.path);
    } else {
      document = PdfDocument.openData(bytes);
    }
    final opened = await document;
    if (!mounted) {
      await opened.close();
      return;
    }
    _pdfDocument = opened;
    _pdf = PdfControllerPinch(document: Future.value(opened));
  }

  Future<void> _openVideo(Uint8List bytes) async {
    final file = await PlaybackFile.write(bytes, widget.item.extension);
    if (!mounted) {
      await PlaybackFile.remove(file);
      return;
    }
    _file = file;
    final controller = VideoPlayerController.file(file);
    _video = controller;
    await controller.initialize();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    final photo = _photo;
    if (photo != null) unawaited(photo.evict());
    _pdf?.dispose();
    unawaited(_closePreview().onError((_, _) {}));
    super.dispose();
  }

  Future<void> _closePreview() async {
    try {
      await _video?.dispose();
      await _pdfDocument?.close();
    } finally {
      final file = _file;
      if (file != null) await PlaybackFile.remove(file);
    }
  }

  String _videoTime(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _seek(VideoPlayerController video, VideoPlayerValue value, int seconds) {
    final target = (value.position.inMilliseconds + seconds * 1000).clamp(
      0,
      value.duration.inMilliseconds,
    );
    unawaited(video.seekTo(Duration(milliseconds: target)));
  }

  Widget _error(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.broken_image_outlined, size: 32),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(message, textAlign: TextAlign.center),
          ),
          TextButton(onPressed: widget.onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return _error('This file couldn’t be opened.');
    }
    if (_photo case final photo?) {
      return SizedBox.expand(
        child: InteractiveViewer(
          child: Image(
            image: photo,
            fit: BoxFit.contain,
            semanticLabel: widget.item.name,
            errorBuilder: (_, _, _) =>
                _error('This image couldn’t be displayed.'),
          ),
        ),
      );
    }
    if (_text case final value?) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Text(value),
      );
    }
    if (_pdf case final pdf?) {
      return PdfViewPinch(
        controller: pdf,
        onDocumentError: (_) {
          if (mounted) setState(() => _failed = true);
        },
      );
    }
    final video = _video;
    if (video != null && video.value.isInitialized) {
      return ValueListenableBuilder(
        valueListenable: video,
        child: VideoPlayer(video),
        builder: (_, value, player) => value.hasError
            ? _error('This video couldn’t be played.')
            : Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: AspectRatio(
                        aspectRatio: value.aspectRatio,
                        child: player,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: Column(
                        children: [
                          VideoProgressIndicator(video, allowScrubbing: true),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_videoTime(value.position)),
                              Text(_videoTime(value.duration)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              vaultAction(
                                value.volume == 0
                                    ? Icons.volume_off_outlined
                                    : Icons.volume_up_outlined,
                                value.volume == 0
                                    ? 'Unmute audio'
                                    : 'Mute audio',
                                () =>
                                    video.setVolume(value.volume == 0 ? 1 : 0),
                              ),
                              IconButton(
                                tooltip: 'Rewind 10 seconds',
                                onPressed: () => _seek(video, value, -10),
                                icon: const Icon(Icons.replay_10),
                              ),
                              IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFF35C58B),
                                  foregroundColor: const Color(0xFF062417),
                                ),
                                tooltip: value.isPlaying ? 'Pause' : 'Play',
                                onPressed: value.isPlaying
                                    ? video.pause
                                    : video.play,
                                icon: AnimatedSwitcher(
                                  duration: SealedMotion.duration(
                                    context,
                                    SealedMotion.pressIn,
                                  ),
                                  child: Icon(
                                    value.isPlaying
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    key: ValueKey(value.isPlaying),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Forward 10 seconds',
                                onPressed: () => _seek(video, value, 10),
                                icon: const Icon(Icons.forward_10),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      );
    }
    return const Center(
      child: CircularProgressIndicator(semanticsLabel: 'Opening file'),
    );
  }
}
