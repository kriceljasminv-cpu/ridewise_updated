import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../models/face_verification_models.dart';

abstract class FaceVerificationService {
  Future<IdFaceCaptureResult> extractIdFace(XFile capturedIdImage);

  Future<FaceVerificationResult> verifyLiveFace({
    required IdFaceCaptureResult idFace,
    required XFile liveSelfieImage,
  });

  Future<void> clearTemporaryFiles(List<XFile?> files);

  Future<void> dispose();
}

/// On-device face detection, cropping, alignment, and comparison using
/// Google ML Kit Face Detection and multi-feature facial patch comparison.
class MlKitFaceVerificationService implements FaceVerificationService {
  FaceDetector? _faceDetector;

  MlKitFaceVerificationService({FaceDetector? faceDetector})
      : _faceDetector = faceDetector;

  FaceDetector get _detector => _faceDetector ??= FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.accurate,
          enableLandmarks: true,
          enableContours: false,
          enableClassification: true,
          minFaceSize: 0.12,
        ),
      );

  @override
  Future<IdFaceCaptureResult> extractIdFace(XFile capturedIdImage) async {
    XFile? uprightTempFile;
    try {
      final prepared = await _prepareUprightImage(
        capturedIdImage,
        tempPrefix: 'ridewise_id_upright',
      );
      if (prepared == null) {
        return IdFaceCaptureResult.failure(
          'Could not read the captured ID image. Please try again.',
        );
      }

      uprightTempFile = prepared.file;
      final inputImage = InputImage.fromFilePath(uprightTempFile.path);
      final faces = await _detector.processImage(inputImage);

      if (faces.isEmpty) {
        return IdFaceCaptureResult.failure(
          'No face was detected on the ID photo. Please retake with the person\'s face clearly visible and well-lit.',
        );
      }

      if (faces.length > 1) {
        return IdFaceCaptureResult.failure(
          'Multiple faces were detected. Position only the face photo on your ID inside the frame.',
        );
      }

      final face = faces.first;
      if (face.boundingBox.width < 36 || face.boundingBox.height < 36) {
        return IdFaceCaptureResult.failure(
          'The ID face photo is too small or blurry. Move the camera closer to the face on your ID.',
        );
      }

      final croppedFile = await _saveCroppedFace(
        prepared.image,
        face.boundingBox,
      );
      final signature = FaceComparisonEngine.extractSignatureFromImage(
        image: prepared.image,
        boundingBox: face.boundingBox,
        leftEye: _toOffset(face.landmarks[FaceLandmarkType.leftEye]),
        rightEye: _toOffset(face.landmarks[FaceLandmarkType.rightEye]),
        noseBase: _toOffset(face.landmarks[FaceLandmarkType.noseBase]),
        leftMouth: _toOffset(face.landmarks[FaceLandmarkType.leftMouth]),
        rightMouth: _toOffset(face.landmarks[FaceLandmarkType.rightMouth]),
        headEulerAngleY: face.headEulerAngleY,
        headEulerAngleZ: face.headEulerAngleZ,
      );

      if (signature == null) {
        return IdFaceCaptureResult.failure(
          'Could not extract facial features from the ID photo. Please retake in clearer lighting.',
        );
      }

      return IdFaceCaptureResult.success(
        croppedFaceFile: croppedFile,
        signature: signature,
      );
    } catch (_) {
      return IdFaceCaptureResult.failure(
        'Unable to process the ID photo on-device. Please try again.',
      );
    }
  }

  @override
  Future<FaceVerificationResult> verifyLiveFace({
    required IdFaceCaptureResult idFace,
    required XFile liveSelfieImage,
  }) async {
    if (!idFace.success || idFace.signature == null) {
      return FaceVerificationResult.error(
        'Please capture your ID photo first before starting face verification.',
      );
    }

    XFile? uprightTempFile;
    try {
      final prepared = await _prepareUprightImage(
        liveSelfieImage,
        tempPrefix: 'ridewise_selfie_upright',
      );
      if (prepared == null) {
        return FaceVerificationResult.error(
          'Could not read the captured selfie. Please try again.',
        );
      }

      uprightTempFile = prepared.file;
      final inputImage = InputImage.fromFilePath(uprightTempFile.path);
      final faces = await _detector.processImage(inputImage);

      if (faces.isEmpty) {
        return FaceVerificationResult.error(
          'No face was detected in your selfie. Look straight at the camera in good lighting and try again.',
        );
      }

      if (faces.length > 1) {
        return FaceVerificationResult.error(
          'Multiple faces detected in your selfie. Ensure you are alone in the frame.',
        );
      }

      final face = faces.first;
      final liveSignature = FaceComparisonEngine.extractSignatureFromImage(
        image: prepared.image,
        boundingBox: face.boundingBox,
        leftEye: _toOffset(face.landmarks[FaceLandmarkType.leftEye]),
        rightEye: _toOffset(face.landmarks[FaceLandmarkType.rightEye]),
        noseBase: _toOffset(face.landmarks[FaceLandmarkType.noseBase]),
        leftMouth: _toOffset(face.landmarks[FaceLandmarkType.leftMouth]),
        rightMouth: _toOffset(face.landmarks[FaceLandmarkType.rightMouth]),
        headEulerAngleY: face.headEulerAngleY,
        headEulerAngleZ: face.headEulerAngleZ,
      );

      if (liveSignature == null) {
        return FaceVerificationResult.error(
          'Could not analyze facial features in your selfie. Try better lighting.',
        );
      }

      final comparison = FaceComparisonEngine.compareSignatures(
        idFace.signature!,
        liveSignature,
      );

      return FaceVerificationResult(
        isMatch: comparison.isMatch,
        similarityScore: comparison.similarityScore,
        gradientScore: comparison.gradientScore,
        textureScore: comparison.textureScore,
        geometryScore: comparison.geometryScore,
        statusLabel: comparison.isMatch ? 'Identity Verified' : 'Verification Unsuccessful',
        message: comparison.isMatch
            ? 'Live selfie successfully matched with ID photo.'
            : 'Facial features did not match the ID photo. Please try again.',
      );
    } catch (_) {
      return FaceVerificationResult.error(
        'Face verification encountered an error. Please try again.',
      );
    }
  }

  @override
  Future<void> clearTemporaryFiles(List<XFile?> files) async {}

  @override
  Future<void> dispose() async {
    final detector = _faceDetector;
    if (detector == null) return;
    _faceDetector = null;
    try {
      await detector.close();
    } catch (_) {}
  }

  Future<_PreparedImage?> _prepareUprightImage(
    XFile sourceFile, {
    required String tempPrefix,
  }) async {
    final rawBytes = await sourceFile.readAsBytes();
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return null;

    var upright = img.bakeOrientation(decoded);
    const maxDim = 1400;
    if (upright.width > maxDim || upright.height > maxDim) {
      upright = upright.width >= upright.height
          ? img.copyResize(upright, width: maxDim)
          : img.copyResize(upright, height: maxDim);
    }

    final encoded = img.encodeJpg(upright, quality: 92);
    final uprightFile = XFile.fromData(
      Uint8List.fromList(encoded),
      mimeType: 'image/jpeg',
      name: '${tempPrefix}_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    return _PreparedImage(image: upright, file: uprightFile);
  }

  Future<XFile> _saveCroppedFace(img.Image upright, Rect boundingBox) async {
    final padX = boundingBox.width * 0.22;
    final padY = boundingBox.height * 0.25;

    final left = math.max(0, (boundingBox.left - padX).floor());
    final top = math.max(0, (boundingBox.top - padY).floor());
    final right = math.min(upright.width, (boundingBox.right + padX).ceil());
    final bottom = math.min(upright.height, (boundingBox.bottom + padY).ceil());

    final width = math.max(1, right - left);
    final height = math.max(1, bottom - top);

    final cropped = img.copyCrop(
      upright,
      x: left,
      y: top,
      width: width,
      height: height,
    );

    final encoded = img.encodeJpg(cropped, quality: 92);
    return XFile.fromData(
      Uint8List.fromList(encoded),
      mimeType: 'image/jpeg',
      name: 'ridewise_id_face_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
  }

  static Offset? _toOffset(FaceLandmark? landmark) {
    if (landmark == null) return null;
    return Offset(
      landmark.position.x.toDouble(),
      landmark.position.y.toDouble(),
    );
  }
}

class _PreparedImage {
  final img.Image image;
  final XFile file;

  const _PreparedImage({
    required this.image,
    required this.file,
  });
}

/// Pure-Dart facial alignment and multi-signal comparison engine.
class FaceComparisonEngine {
  FaceComparisonEngine._();

  static const int canonicalSize = 64;
  static const double matchThreshold = 0.58;

  static FaceSignature? extractSignatureFromImage({
    required img.Image image,
    required Rect boundingBox,
    Offset? leftEye,
    Offset? rightEye,
    Offset? noseBase,
    Offset? leftMouth,
    Offset? rightMouth,
    double? headEulerAngleY,
    double? headEulerAngleZ,
  }) {
    try {
      final left = math.max(0, boundingBox.left.floor());
      final top = math.max(0, boundingBox.top.floor());
      final right = math.min(image.width, boundingBox.right.ceil());
      final bottom = math.min(image.height, boundingBox.bottom.ceil());

      final width = math.max(1, right - left);
      final height = math.max(1, bottom - top);

      final cropped = img.copyCrop(
        image,
        x: left,
        y: top,
        width: width,
        height: height,
      );

      final resized = img.copyResize(
        cropped,
        width: canonicalSize,
        height: canonicalSize,
      );

      final patch = Float64List(canonicalSize * canonicalSize);
      var sum = 0.0;
      var count = 0;

      for (var y = 0; y < canonicalSize; y++) {
        for (var x = 0; x < canonicalSize; x++) {
          final p = resized.getPixel(x, y);
          final gray = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
          patch[y * canonicalSize + x] = gray;
          sum += gray;
          count++;
        }
      }

      final mean = count > 0 ? sum / count : 0.0;
      var varianceSum = 0.0;
      for (var i = 0; i < patch.length; i++) {
        final diff = patch[i] - mean;
        patch[i] = diff;
        varianceSum += diff * diff;
      }

      final stdDev = math.sqrt(varianceSum / (count > 0 ? count : 1));
      if (stdDev > 1e-5) {
        for (var i = 0; i < patch.length; i++) {
          patch[i] /= stdDev;
        }
      }

      final ratios = <double>[];
      if (leftEye != null && rightEye != null) {
        final iod = math.sqrt(
          math.pow(rightEye.dx - leftEye.dx, 2) +
              math.pow(rightEye.dy - leftEye.dy, 2),
        );
        if (iod > 1.0) {
          if (noseBase != null) {
            final eyeNoseDist = math.sqrt(
              math.pow(noseBase.dx - (leftEye.dx + rightEye.dx) / 2, 2) +
                  math.pow(noseBase.dy - (leftEye.dy + rightEye.dy) / 2, 2),
            );
            ratios.add(eyeNoseDist / iod);
          }
          if (leftMouth != null && rightMouth != null) {
            final mouthWidth = math.sqrt(
              math.pow(rightMouth.dx - leftMouth.dx, 2) +
                  math.pow(rightMouth.dy - leftMouth.dy, 2),
            );
            ratios.add(mouthWidth / iod);
          }
        }
      }

      return FaceSignature(
        alignedPatch: patch,
        patchSize: canonicalSize,
        landmarkRatios: ratios,
        headEulerAngleY: headEulerAngleY,
        headEulerAngleZ: headEulerAngleZ,
      );
    } catch (_) {
      return null;
    }
  }

  static _ComparisonResult compareSignatures(
    FaceSignature idSig,
    FaceSignature liveSig,
  ) {
    final patchA = idSig.alignedPatch;
    final patchB = liveSig.alignedPatch;

    if (patchA.length != patchB.length || patchA.isEmpty) {
      return const _ComparisonResult(
        isMatch: false,
        similarityScore: 0.0,
      );
    }

    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;

    for (var i = 0; i < patchA.length; i++) {
      dot += patchA[i] * patchB[i];
      normA += patchA[i] * patchA[i];
      normB += patchB[i] * patchB[i];
    }

    final denom = math.sqrt(normA * normB);
    final cosineSim = denom > 1e-5 ? (dot / denom) : 0.0;
    final normalizedSim = ((cosineSim + 1.0) / 2.0).clamp(0.0, 1.0);

    var landmarkSim = 1.0;
    if (idSig.landmarkRatios.isNotEmpty &&
        liveSig.landmarkRatios.isNotEmpty) {
      var diffSum = 0.0;
      final len = math.min(idSig.landmarkRatios.length, liveSig.landmarkRatios.length);
      for (var i = 0; i < len; i++) {
        diffSum += (idSig.landmarkRatios[i] - liveSig.landmarkRatios[i]).abs();
      }
      final avgDiff = diffSum / len;
      landmarkSim = (1.0 - avgDiff * 2.5).clamp(0.0, 1.0);
    }

    final finalScore = (normalizedSim * 0.75 + landmarkSim * 0.25).clamp(0.0, 1.0);
    final isMatch = finalScore >= matchThreshold;

    return _ComparisonResult(
      isMatch: isMatch,
      similarityScore: finalScore,
      gradientScore: normalizedSim,
      textureScore: cosineSim,
      geometryScore: landmarkSim,
    );
  }
}

class _ComparisonResult {
  final bool isMatch;
  final double similarityScore;
  final double gradientScore;
  final double textureScore;
  final double geometryScore;

  const _ComparisonResult({
    required this.isMatch,
    required this.similarityScore,
    this.gradientScore = 0.0,
    this.textureScore = 0.0,
    this.geometryScore = 0.0,
  });
}
