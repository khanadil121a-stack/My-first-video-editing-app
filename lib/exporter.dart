import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class ExportProgress extends ChangeNotifier {
  String stage = 'Preparing...';
  double progress = 0;
  Duration elapsed = Duration.zero;
  Duration? remaining;
  bool finished = false;
  bool cancelled = false;
  bool ok = false;
  String? message;

  void change(void Function() f) {
    f();
    notifyListeners();
  }
}

String _fmt(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

Future<void> exportScene({
  required GlobalKey boundaryKey,
  required double duration,
  required Future<void> Function(double t) seekTo,
  required ExportProgress p,
  int fps = 24,
  double targetShortSide = 720,
}) async {
  final watch = Stopwatch()..start();
  Directory? work;

  Duration? eta(double frac) {
    if (frac < 0.02) return null;
    final ms = watch.elapsed.inMilliseconds;
    return Duration(milliseconds: (ms * (1 - frac) / frac).round());
  }

  try {
    try {
      await WakelockPlus.enable();
    } catch (_) {}

    final first = boundaryKey.currentContext?.findRenderObject();
    if (first is! RenderRepaintBoundary) {
      throw 'The canvas is not ready. Please try again.';
    }
    final size = first.size;
    final pr = (targetShortSide / math.min(size.width, size.height))
        .clamp(0.5, 4.0)
        .toDouble();

    final tmp = await getTemporaryDirectory();
    work = Directory(
        '${tmp.path}/export_${DateTime.now().millisecondsSinceEpoch}');
    await work.create(recursive: true);

    final total = math.max(1, (duration * fps).round());

    for (var i = 0; i < total; i++) {
      if (p.cancelled) throw 'Export cancelled.';
      await seekTo(i / fps);
      final obj = boundaryKey.currentContext?.findRenderObject();
      if (obj is! RenderRepaintBoundary) {
        throw 'The canvas was lost during export.';
      }
      final ui.Image img = await obj.toImage(pixelRatio: pr);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) throw 'Could not capture frame ${i + 1}.';
      final name = 'f_${(i + 1).toString().padLeft(5, '0')}.png';
      await File('${work.path}/$name').writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final done = i + 1;
      final frac = done / total * 0.75;
      p.change(() {
        p.stage = 'Step 1 of 3: Capturing frames  ($done / $total)';
        p.progress = frac;
        p.elapsed = watch.elapsed;
        p.remaining = eta(frac);
      });
    }

    final out = '${work.path}/scene.mp4';
    const vf = 'scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p';

    Future<bool> run(String codecArgs) async {
      final c = Completer<bool>();
      final cmd =
          '-y -framerate $fps -i "${work!.path}/f_%05d.png" -vf "$vf" $codecArgs -r $fps -movflags +faststart "$out"';
      await FFmpegKit.executeAsync(
        cmd,
        (session) async {
          final rc = await session.getReturnCode();
          if (!c.isCompleted) c.complete(ReturnCode.isSuccess(rc));
        },
        null,
        (stats) {
          final f = ((stats.getVideoFrameNumber() as num?)?.toInt()) ?? 0;
          if (f > 0) {
            final frac = 0.75 + (f / total).clamp(0.0, 1.0).toDouble() * 0.2;
            p.change(() {
              p.stage = 'Step 2 of 3: Creating the video  ($f / $total frames)';
              p.progress = frac;
              p.elapsed = watch.elapsed;
              p.remaining = eta(frac);
            });
          }
        },
      );
      return c.future;
    }

    p.change(() {
      p.stage = 'Step 2 of 3: Creating the video...';
      p.progress = 0.75;
      p.elapsed = watch.elapsed;
      p.remaining = eta(0.75);
    });

    var ok = await run('-c:v h264_mediacodec -b:v 8M');
    if (!ok) {
      if (p.cancelled) throw 'Export cancelled.';
      p.change(() {
        p.stage = 'Step 2 of 3: Trying compatible mode...';
      });
      ok = await run('-c:v mpeg4 -q:v 3');
    }
    if (!ok) {
      if (p.cancelled) throw 'Export cancelled.';
      throw 'Video encoding failed on this phone.';
    }

    p.change(() {
      p.stage = 'Step 3 of 3: Saving to your gallery...';
      p.progress = 0.97;
      p.elapsed = watch.elapsed;
      p.remaining = null;
    });
    await Gal.putVideo(out, album: 'Scene Studio');

    p.change(() {
      p.ok = true;
      p.progress = 1;
      p.elapsed = watch.elapsed;
      p.message =
          'Your video was saved to the gallery (album: Scene Studio).\nTotal time: ${_fmt(watch.elapsed)}';
    });
  } catch (e) {
    p.change(() {
      p.ok = false;
      p.message = e is String ? e : 'Export failed: $e';
    });
  } finally {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    try {
      if (work != null && await work.exists()) {
        await work.delete(recursive: true);
      }
    } catch (_) {}
    p.change(() {
      p.finished = true;
    });
  }
}

class ExportDialog extends StatelessWidget {
  final ExportProgress progress;
  const ExportDialog({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, _) {
          final p = progress;
          final cs = Theme.of(context).colorScheme;
          final pct = (p.progress * 100).round();
          final left = p.remaining == null
              ? ''
              : '   •   About ${_fmt(p.remaining!)} left';
          final timing = '$pct%   •   Elapsed ${_fmt(p.elapsed)}$left';
          final title = p.finished
              ? (p.ok ? 'Export complete' : 'Export stopped')
              : 'Exporting video';
          return AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!p.finished) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Keep this screen ON and stay in the app. Do NOT lock the phone, press Home, switch apps or close the app until the export is finished.',
                        style: TextStyle(
                          color: cs.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(p.stage),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: p.progress.clamp(0.0, 1.0).toDouble(),
                    ),
                    const SizedBox(height: 8),
                    Text(timing, style: const TextStyle(fontSize: 12)),
                  ],
                  if (p.finished) Text(p.message ?? ''),
                ],
              ),
            ),
            actions: [
              if (!p.finished)
                TextButton(
                  onPressed: p.cancelled
                      ? null
                      : () {
                          p.change(() {
                            p.cancelled = true;
                            p.stage = 'Cancelling...';
                          });
                          try {
                            FFmpegKit.cancel();
                          } catch (_) {}
                        },
                  child: const Text('Cancel'),
                ),
              if (p.finished)
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
            ],
          );
        },
      ),
    );
  }
}
