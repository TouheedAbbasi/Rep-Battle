import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class PoseRepUpdate {
  const PoseRepUpdate({
    required this.reps,
    required this.formScore,
    required this.repJustCompleted,
    required this.isDownPhase,
  });

  final int reps;
  final int formScore;
  final bool repJustCompleted;
  final bool isDownPhase;
}

/// Real-time on-device ML Kit pose detector for push-up rep counting & form scoring.
class PoseDetectionService {
  PoseDetectionService()
      : _detector = PoseDetector(
          options: PoseDetectorOptions(
            mode: PoseDetectionMode.stream,
            model: PoseDetectionModel.base,
          ),
        );

  final PoseDetector _detector;
  bool _isProcessing = false;
  bool _isDown = false;
  int _reps = 0;
  int _lastFormScore = 100;
  DateTime _lastRepAt = DateTime.fromMillisecondsSinceEpoch(0);

  int get reps => _reps;
  int get formScore => _lastFormScore;

  void reset() {
    _isDown = false;
    _reps = 0;
    _lastFormScore = 100;
    _lastRepAt = DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<PoseRepUpdate?> processCameraImage({
    required CameraImage image,
    required int sensorOrientation,
  }) async {
    if (_isProcessing) return null;
    _isProcessing = true;

    try {
      final InputImage? inputImage = _toInputImage(image, sensorOrientation);
      if (inputImage == null) return null;

      final List<Pose> poses = await _detector.processImage(inputImage);
      if (poses.isEmpty) return null;

      final Pose pose = poses.first;
      final double? elbowAngle = _computeBestElbowAngle(pose);
      if (elbowAngle == null) return null;

      bool completed = false;
      if (!_isDown && elbowAngle < 95) {
        _isDown = true;
        _lastFormScore = _scoreDepth(elbowAngle);
      } else if (_isDown && elbowAngle > 155) {
        final DateTime now = DateTime.now();
        if (now.difference(_lastRepAt).inMilliseconds >= 500) {
          _isDown = false;
          _reps += 1;
          _lastRepAt = now;
          completed = true;
        }
      }

      return PoseRepUpdate(
        reps: _reps,
        formScore: _lastFormScore,
        repJustCompleted: completed,
        isDownPhase: _isDown,
      );
    } on Object {
      return null;
    } finally {
      _isProcessing = false;
    }
  }

  InputImage? _toInputImage(CameraImage image, int sensorOrientation) {
    final InputImageRotation? rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    final Object? rawFormat = image.format.raw;
    if (rawFormat is! int) return null;
    final InputImageFormat? format = InputImageFormatValue.fromRawValue(rawFormat);
    if (rotation == null || format == null || image.planes.isEmpty) return null;

    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final Uint8List bytes = allBytes.done().buffer.asUint8List();

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  /// Ignores joints the model is only guessing, to avoid false reps.
  PoseLandmark? _visible(Pose pose, PoseLandmarkType type) {
    final PoseLandmark? mark = pose.landmarks[type];
    return mark != null && mark.likelihood >= 0.5 ? mark : null;
  }

  double? _computeBestElbowAngle(Pose pose) {
    final PoseLandmark? lShoulder = _visible(pose, PoseLandmarkType.leftShoulder);
    final PoseLandmark? lElbow = _visible(pose, PoseLandmarkType.leftElbow);
    final PoseLandmark? lWrist = _visible(pose, PoseLandmarkType.leftWrist);

    final PoseLandmark? rShoulder = _visible(pose, PoseLandmarkType.rightShoulder);
    final PoseLandmark? rElbow = _visible(pose, PoseLandmarkType.rightElbow);
    final PoseLandmark? rWrist = _visible(pose, PoseLandmarkType.rightWrist);

    double? leftAngle;
    if (lShoulder != null && lElbow != null && lWrist != null) {
      leftAngle = _angleDeg(lShoulder, lElbow, lWrist);
    }
    double? rightAngle;
    if (rShoulder != null && rElbow != null && rWrist != null) {
      rightAngle = _angleDeg(rShoulder, rElbow, rWrist);
    }

    if (leftAngle != null && rightAngle != null) {
      return (leftAngle + rightAngle) / 2.0;
    }
    return leftAngle ?? rightAngle;
  }

  double _angleDeg(PoseLandmark a, PoseLandmark b, PoseLandmark c) {
    final double abX = a.x - b.x;
    final double abY = a.y - b.y;
    final double cbX = c.x - b.x;
    final double cbY = c.y - b.y;

    final double dot = (abX * cbX) + (abY * cbY);
    final double mag = math.sqrt(abX * abX + abY * abY) * math.sqrt(cbX * cbX + cbY * cbY);
    if (mag == 0) return 180;
    final double cosVal = (dot / mag).clamp(-1.0, 1.0);
    return math.acos(cosVal) * (180.0 / math.pi);
  }

  int _scoreDepth(double elbowAngle) {
    if (elbowAngle <= 82) return 98;
    if (elbowAngle <= 90) return 92;
    return 84;
  }

  Future<void> dispose() async {
    await _detector.close();
  }
}
