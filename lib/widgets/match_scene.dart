import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';

import 'animated_pitch_mark.dart';

/// Gece maçı sahnesi (Lottie): top gökten düşer, oyuncu karşılar, vurur,
/// top ağlara gider. Ekranı tamamen kaplar; dar ekranda sanal kamera
/// aksiyonu takip eder. [progress] 0–1 arası sahnenin neresinde olunduğu.
///
/// Dosya yoksa ya da açılamazsa çizilen saha logosu gösterilir.
class MatchScene extends StatelessWidget {
  const MatchScene({super.key, required this.progress});

  final Animation<double> progress;

  static const asset = 'assets/animations/acilis.json';

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: _CameraScene(
        progress: progress,
        child: Lottie.asset(
          asset,
          key: const Key('match-scene'),
          controller: progress,
          fit: BoxFit.fill,
          errorBuilder: (context, error, stack) =>
              const Center(child: AnimatedPitchMark(size: 140)),
        ),
      ),
    );
  }
}

/// Sahneyi ekranı tamamen kaplayacak kadar büyütür (kırpar) ve yatayda
/// aksiyonu izleyen bir "kamera" gibi kaydırır. Dar (dikey) ekranda sahnenin
/// yaklaşık üçte biri görünür; kamera o anki aksiyonun üstünde durur.
class _CameraScene extends StatelessWidget {
  const _CameraScene({required this.progress, required this.child});

  final Animation<double> progress;
  final Widget child;

  static const _sceneWidth = 1440.0;
  static const _sceneHeight = 1024.0;
  static const _frames = 585.0;

  /// (kare, aksiyonun yatay merkezi 0–1). Kareler sahnenin kendi sayacı;
  /// değerler animasyonun her 5 karesi ölçülüp yumuşatılarak çıkarıldı.
  static const _track = <(int, double)>[
    (0, 0.3),
    (20, 0.364),
    (40, 0.448),
    (60, 0.489),
    (80, 0.495),
    (100, 0.513),
    (120, 0.539),
    (140, 0.532),
    (160, 0.52),
    (180, 0.523),
    (200, 0.525),
    (220, 0.47),
    (240, 0.411),
    (260, 0.394),
    (280, 0.436),
    (300, 0.474),
    (320, 0.482),
    (340, 0.48),
    (360, 0.411),
    (380, 0.42),
    (400, 0.563),
    (420, 0.678),
    (440, 0.63),
    (460, 0.519),
    (480, 0.465),
    (500, 0.487),
    (520, 0.549),
    (540, 0.548),
    (560, 0.55),
    (580, 0.557),
  ];

  static double focusAt(double t) {
    final frame = t.clamp(0.0, 1.0) * _frames;
    for (var i = 0; i < _track.length - 1; i++) {
      final (f0, x0) = _track[i];
      final (f1, x1) = _track[i + 1];
      if (frame <= f1) {
        final k = ((frame - f0) / (f1 - f0)).clamp(0.0, 1.0);
        // Kamera yumuşak hızlanıp yavaşlasın.
        return x0 + (x1 - x0) * Curves.easeInOut.transform(k);
      }
    }
    return _track.last.$2;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final scale = math.max(width / _sceneWidth, height / _sceneHeight);
        final sceneWidth = _sceneWidth * scale;
        final sceneHeight = _sceneHeight * scale;
        // Ekranda görünen genişlik, sahnenin yüzde kaçı?
        final visible = (width / sceneWidth).clamp(0.0, 1.0);

        return ClipRect(
          child: AnimatedBuilder(
            animation: progress,
            builder: (context, child) {
              final double dx;
              if (visible >= 1) {
                dx = 0;
              } else {
                final left = (focusAt(progress.value) - visible / 2).clamp(
                  0.0,
                  1 - visible,
                );
                dx = left / (1 - visible) * 2 - 1;
              }
              return OverflowBox(
                minWidth: sceneWidth,
                maxWidth: sceneWidth,
                minHeight: sceneHeight,
                maxHeight: sceneHeight,
                alignment: Alignment(dx, 0),
                child: child,
              );
            },
            child: SizedBox(
              width: sceneWidth,
              height: sceneHeight,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

