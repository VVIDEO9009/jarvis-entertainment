import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'glass_ui.dart';

/// Allows HTTPS everywhere and HTTP only in non-release builds.
bool isAllowedVideoPreviewUri(Uri? uri, {required bool isRelease}) =>
    uri != null &&
    uri.hasAuthority &&
    uri.host.isNotEmpty &&
    (uri.scheme == 'https' || (!isRelease && uri.scheme == 'http'));

/// Opens a real network-backed preview for portfolio videos and showreels.
Future<void> showVideoPreview({
  required BuildContext context,
  required String title,
  required String url,
  Map<String, String>? headers,
}) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !isAllowedVideoPreviewUri(uri, isRelease: kReleaseMode)) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Invalid video URL.')),
    );
    return;
  }

  final controller = VideoPlayerController.networkUrl(
    uri,
    httpHeaders: headers ?? const <String, String>{},
  );
  try {
    await controller.initialize().timeout(const Duration(seconds: 30));
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: JarvisGlassCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: Theme.of(dialogContext).textTheme.titleMedium),
                    ),
                    IconButton(
                      tooltip: 'Close video preview',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Flexible(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio > 0
                          ? controller.value.aspectRatio
                          : 16 / 9,
                      child: VideoPlayer(controller),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                VideoProgressIndicator(
                  controller,
                  allowScrubbing: true,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filled(
                      tooltip: controller.value.isPlaying ? 'Pause video' : 'Play video',
                      onPressed: () {
                        setDialogState(() {
                          if (controller.value.isPlaying) {
                            controller.pause();
                          } else {
                            controller.play();
                          }
                        });
                      },
                      icon: Icon(controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Video preview unavailable'),
          content: const Text('Video load nahi ho paaya. Link ya network access check karein.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CLOSE'),
            ),
          ],
        ),
      );
    }
  } finally {
    await controller.dispose();
  }
}


/// Plays a gallery-selected local video before it is uploaded.
Future<void> showLocalVideoPreview({
  required BuildContext context,
  required String title,
  required String filePath,
}) async {
  if (kIsWeb) return;
  final controller = VideoPlayerController.file(File(filePath));
  try {
    await controller.initialize().timeout(const Duration(seconds: 20));
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: JarvisGlassCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Expanded(child: Text(title,
                    style: Theme.of(dialogContext).textTheme.titleMedium)),
                  IconButton(
                    tooltip: 'Close video preview',
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close),
                  ),
                ]),
                Flexible(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio > 0
                          ? controller.value.aspectRatio : 16 / 9,
                      child: VideoPlayer(controller),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                IconButton.filled(
                  tooltip: controller.value.isPlaying ? 'Pause video' : 'Play video',
                  onPressed: () {
                    setDialogState(() {
                      if (controller.value.isPlaying) {
                        controller.pause();
                      } else {
                        controller.play();
                      }
                    });
                  },
                  icon: Icon(controller.value.isPlaying
                      ? Icons.pause : Icons.play_arrow),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Selected video ka preview load nahi hua.')),
      );
    }
  } finally {
    await controller.dispose();
  }
}
