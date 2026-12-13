import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../models/id_document_type.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

/// Camera Capture Screen (Figma node 5-12025)
/// Shows live camera preview in a square viewport, Take Picture,
/// Retake Photo, and Confirm Document controls.
class DocumentCaptureScreen extends StatefulWidget {
  final IdDocumentType? idType;

  const DocumentCaptureScreen({super.key, this.idType});

  @override
  State<DocumentCaptureScreen> createState() => _DocumentCaptureScreenState();
}

class _DocumentCaptureScreenState extends State<DocumentCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  XFile? _capturedFile;
  bool _initializing = true;
  String? _permissionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (mounted) {
        setState(() {
          _permissionError =
              'Camera permission is required to capture your ID document.';
          _initializing = false;
        });
      }
      return;
    }

    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        if (mounted) {
          setState(() {
            _permissionError = 'No camera available on this device.';
            _initializing = false;
          });
        }
        return;
      }

      final camera = _cameras!.first;
      _controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await _controller!.initialize();
      if (mounted) {
        setState(() {
          _initializing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _permissionError = 'Could not initialize camera: ${e.toString()}';
          _initializing = false;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _takePicture() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      final xFile = await _controller!.takePicture();
      if (mounted) {
        setState(() {
          _capturedFile = xFile;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to capture: ${e.toString()}'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  void _retake() {
    setState(() {
      _capturedFile = null;
    });
  }

  void _confirm() {
    if (_capturedFile == null) return;
    Navigator.of(context).pop(_capturedFile);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: RegistrationNavHeader(
                title: 'ID autofill',
                currentStep: 2,
                onBack: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Text('02 / CAMERA CAPTURE', style: AppTypography.stepTag),
                    const SizedBox(height: 12),
                    Text(
                      _capturedFile != null
                          ? 'Review captured photo'
                          : 'Position your ID inside frame',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _capturedFile != null
                          ? 'Make sure all text and edges are sharp and clearly readable.'
                          : 'Align all four corners of your ID card within the guide box.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 24),

                    // Camera Preview or Captured Image Viewport
                    Center(
                      child: Container(
                        width: 320,
                        height: 320,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.brandDarkGreen,
                            width: 2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: _buildViewport(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: _capturedFile != null
                  ? Column(
                      children: [
                        PrimaryButton(
                          key: const Key('doc_capture_confirm_button'),
                          label: 'Confirm and continue',
                          onPressed: _confirm,
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: OutlinedButton(
                            key: const Key('doc_capture_retake_button'),
                            onPressed: _retake,
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.brandDarkGreen, width: 1.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            child: Text(
                              'Retake photo',
                              style: AppTypography.buttonText.copyWith(color: AppColors.brandDarkGreen),
                            ),
                          ),
                        ),
                      ],
                    )
                  : PrimaryButton(
                      key: const Key('doc_capture_shutter_button'),
                      label: 'Take picture',
                      onPressed: _takePicture,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewport() {
    if (_permissionError != null) {
      return _ErrorOverlay(message: _permissionError!);
    }

    if (_capturedFile != null) {
      return Image.network(_capturedFile!.path, fit: BoxFit.cover);
    }

    if (_initializing) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandLime),
      );
    }

    if (_controller == null || !_controller!.value.isInitialized) {
      return const _ErrorOverlay(message: 'Camera not initialized.');
    }

    return CameraPreview(_controller!);
  }
}

class _ErrorOverlay extends StatelessWidget {
  final String message;
  const _ErrorOverlay({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black87,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
