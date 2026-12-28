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

class ExportPreset {
  final String name;
  final String detail;
  final double shortSide;
  final int fps;
  const ExportPreset(this.name, this.detail, this.shortSide, this.fps);
}

const List<ExportPreset> exportPresets = [
  ExportPreset('Draft', '480p • 15 fps (fastest)', 480, 15),
  ExportPreset('Standard', '720p • 24 fps', 720, 24),
  ExportPreset('Smooth', '720p • 30 fps', 720, 30),
];

class ExportAudio {
  final String path;
  final double start;
  final double volume;
  const ExportAudio(this.path, this.start, this.volume);
}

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

Future<void> _cleanOldExports(Directory tmp) async {
  try {
    await for (final e in tmp.list()) {
      final name = e.path.split(Platform.pathSeparator).last;
      if (e is Directory && name.startsWith('export_')) {
        await e.delete(recursive: true);
      }
    }
  } catch (_) {}
}

Future<void> exportScene({
  required GlobalKey boundaryKey,
  required double duration,
  required Future<void> Function(double t) seekTo,
  required ExportProgress p,
  required ExportPreset preset,
  required List<ExportAudio> audio,
}) async {
  final fps = preset.fps;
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
    final pr = (preset.shortSide / math.min(size.width, size.height))
        .clamp(0.5, 4.0)
        .toDouble();

    final tmp = await getTemporaryDirectory();
    await _cleanOldExports(tmp);
    work = Directory(
        '${tmp.path}/export_${DateTime.now().millisecondsSinceEpoch}');
    await work.create(recursive: true);

    final total = math.max(1, (duration * fps).round());

    Object? saveError;
    Future<void> saveFrame(ui.Image img, String path) async {
      try {
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw 'Could not encode a frame.';
        await File(path).writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } catch (e) {
        saveError ??= e;
      } finally {
        img.dispose();
      }
    }

    final pending = <Future<void>>[];
    for (var i = 0; i < total; i++) {
      if (p.cancelled) throw 'Export cancelled.';
      if (saveError != null) throw 'Could not save a frame: $saveError';
      await seekTo(i / fps);
      final obj = boundaryKey.currentContext?.findRenderObject();
      if (obj is! RenderRepaintBoundary) {
        throw 'The canvas was lost during export.';
      }
      final ui.Image img = await obj.toImage(pixelRatio: pr);
      final name = 'f_${(i + 1).toString().padLeft(5, '0')}.png';
      pending.add(saveFrame(img, '${work.path}/$name'));
      if (pending.length >= 3) {
        await pending.removeAt(0);
      }
      final done = i + 1;
      final frac = done / total * 0.75;
      p.change(() {
        p.stage = 'Step 1 of 3: Capturing frames  ($done / $total)';
        p.progress = frac;
        p.elapsed = watch.elapsed;
        p.remaining = eta(frac);
      });
    }
    await Future.wait(pending);
    if (saveError != null) throw 'Could not save a frame: $saveError';
    final captureDone = watch.elapsed;

    final out = '${work.path}/scene.mp4';
    const vf = 'scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p';
    final secs = (total / fps).toStringAsFixed(3);
    final usable = [
      for (final a in audio)
        if (a.start < duration && File(a.path).existsSync()) a
    ];
    final logs = <String>[];

    String buildCmd(String vcodec, bool withAudio) {
      final input = '-y -framerate $fps -i "${work!.path}/f_%05d.png"';
      if (!withAudio || usable.isEmpty) {
        return '$input -vf "$vf" $vcodec -r $fps -movflags +faststart "$out"';
      }
      final ins = StringBuffer();
      final labels = StringBuffer();
      final parts = <String>['[0:v]$vf[v]'];
      for (var k = 0; k < usable.length; k++) {
        final a = usable[k];
        ins.write(' -i "${a.path}"');
        final ms = (a.start * 1000).round();
        final vol = a.volume.clamp(0.0, 1.0).toStringAsFixed(2);
        parts.add(
            '[${k + 1}:a]aformat=sample_rates=44100:channel_layouts=stereo,adelay=$ms:all=1,volume=$vol[a$k]');
        labels.write('[a$k]');
      }
      if (usable.length == 1) {
        parts.add('[a0]anull[aout]');
      } else {
        parts.add(
            '${labels}amix=inputs=${usable.length}:duration=longest:normalize=0[aout]');
      }
      final fc = parts.join(';');
      return '$input$ins -filter_complex "$fc" -map "[v]" -map "[aout]" $vcodec -c:a aac -b:a 192k -r $fps -t $secs -movflags +faststart "$out"';
    }

    Future<bool> run(String cmd) async {
      final c = Completer<bool>();
      await FFmpegKit.executeAsync(
        cmd,
        (session) async {
          final rc = await session.getReturnCode();
          if (!c.isCompleted) c.complete(ReturnCode.isSuccess(rc));
        },
        (log) {
          logs.add('${log.getMessage()}');
          if (logs.length > 8) logs.removeAt(0);
        },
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

    final br = preset.shortSide <= 480 ? '4M' : '8M';
    final hw = '-c:v h264_mediacodec -b:v $br';
    const sw = '-c:v mpeg4 -q:v 3';
    var encoder = 'Hardware (fast)';
    var audioAdded = usable.isNotEmpty;
    String? audioNote;

    var ok = await run(buildCmd(hw, true));
    if (!ok) {
      if (p.cancelled) throw 'Export cancelled.';
      encoder = 'Compatible mode';
      p.change(() {
        p.stage = 'Step 2 of 3: Trying compatible mode...';
      });
      ok = await run(buildCmd(sw, true));
    }
    if (!ok && usable.isNotEmpty) {
      if (p.cancelled) throw 'Export cancelled.';
      audioAdded = false;
      final tail = logs.where((l) => l.trim().isNotEmpty).toList();
      final last = tail.length > 3 ? tail.sublist(tail.length - 3) : tail;
      audioNote =
          'Audio could not be added, so this video has no sound.\nDetails: ${last.join(' | ').trim()}';
      p.change(() {
        p.stage = 'Step 2 of 3: Trying again without audio...';
      });
      encoder = 'Hardware (fast)';
      ok = await run(buildCmd(hw, false));
      if (!ok) {
        encoder = 'Compatible mode';
        ok = await run(buildCmd(sw, false));
      }
    }
    if (!ok) {
      if (p.cancelled) throw 'Export cancelled.';
      throw 'Video encoding failed on this phone.';
    }
    final encodeDone = watch.elapsed;

    p.change(() {
      p.stage = 'Step 3 of 3: Saving to your gallery...';
      p.progress = 0.97;
      p.elapsed = watch.elapsed;
      p.remaining = null;
    });
    await Gal.putVideo(out, album: 'Scene Studio');

    final String audioLine;
    if (usable.isEmpty) {
      audioLine = audio.isEmpty
          ? 'Audio: none'
          : 'Audio: skipped (clips start after the scene ends, or files are missing)';
    } else if (audioAdded) {
      audioLine = 'Audio: ${usable.length} clip(s) mixed in';
    } else {
      audioLine = audioNote ?? 'Audio could not be added.';
    }

    p.change(() {
      p.ok = true;
      p.progress = 1;
      p.elapsed = watch.elapsed;
      p.message =
          'Your video was saved to the gallery (album: Scene Studio).\n\n'
          'Quality: ${preset.name} (${preset.detail})\n'
          '$audioLine\n'
          'Capturing: ${_fmt(captureDone)}   Encoding: ${_fmt(encodeDone - captureDone)}\n'
          'Encoder: $encoder\n'
          'Total time: ${_fmt(watch.elapsed)}';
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
