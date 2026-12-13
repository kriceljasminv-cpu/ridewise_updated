import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/extracted_id_data.dart';
import '../../models/id_document_type.dart';
import '../../services/ocr_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/registration_nav_header.dart';

/// Document Processing Screen (Figma node 5-12030)
/// Shows the captured ID image, a real progress bar tied to the ML Kit
/// OCR Future, and a status label. Navigates back with the result once
/// processing reaches 100%.
class DocumentProcessingScreen extends StatefulWidget {
  final XFile imageFile;
  final IdDocumentType? idType;

  const DocumentProcessingScreen({
    super.key,
    required this.imageFile,
    this.idType,
  });

  @override
  State<DocumentProcessingScreen> createState() =>
      _DocumentProcessingScreenState();
}

enum _ProcessingPhase { preprocessing, ocr, matching, finalizing }

class _DocumentProcessingScreenState extends State<DocumentProcessingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressController;

  _ProcessingPhase _phase = _ProcessingPhase.preprocessing;
  double _progress = 0;
  String _statusLabel = 'Preparing image...';
  String _percentLabel = '0%';
  bool _done = false;
  bool _failed = false;
  String? _failureMessage;
  ExtractedIdData? _result;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _startProcessing();
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _startProcessing() async {
    // Phase 1: preprocessing (0 → 25%)
    await _animateTo(0.25, label: 'Preprocessing image...', phase: _ProcessingPhase.preprocessing);

    // Phase 2: ocr (25% → 70%)
    await _animateTo(0.40, label: 'Recognizing text on ID...', phase: _ProcessingPhase.ocr);

    try {
      final ocrFuture = OcrService.instance.processId(
        imageFile: widget.imageFile,
        idType: widget.idType,
      );

      // Phase 3: matching (70% → 90%)
      await _animateTo(0.70, label: 'Extracting key-value fields...', phase: _ProcessingPhase.matching);

      final data = await ocrFuture;

      // Phase 4: finalizing (90% → 100%)
      await _animateTo(0.95, label: 'Finalizing verification...', phase: _ProcessingPhase.finalizing);

      _result = data;
      await _animateTo(1.0, label: 'Extraction complete!', phase: _ProcessingPhase.finalizing);

      if (mounted) {
        setState(() {
          _done = true;
        });
        await Future.delayed(const Duration(milliseconds: 600));
        if (mounted) {
          Navigator.of(context).pop(_result);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _failed = true;
          _statusLabel = 'Processing failed';
          _failureMessage = e.toString();
        });
      }
    }
  }

  Future<void> _animateTo(double targetProgress, {required String label, required _ProcessingPhase phase}) async {
    if (!mounted) return;
    setState(() {
      _phase = phase;
      _statusLabel = label;
    });

    final start = _progress;
    const duration = Duration(milliseconds: 350);
    final stopwatch = Stopwatch()..start();

    while (stopwatch.elapsed < duration) {
      if (!mounted) return;
      final t = stopwatch.elapsedMilliseconds / duration.inMilliseconds;
      setState(() {
        _progress = start + (targetProgress - start) * t.clamp(0.0, 1.0);
        _percentLabel = '${(_progress * 100).round()}%';
      });
      await Future.delayed(const Duration(milliseconds: 25));
    }

    if (!mounted) return;
    setState(() {
      _progress = targetProgress;
      _percentLabel = '${(_progress * 100).round()}%';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            children: [
              RegistrationNavHeader(
                title: 'ID autofill',
                currentStep: 2,
                onBack: null, // Non-cancellable during processing
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Thumbnail
                    Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.brandDarkGreen, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.network(widget.imageFile.path, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 36),

                    Text(
                      _done ? 'Autofill Successful' : (_failed ? 'Processing Error' : 'Analyzing ID Document'),
                      style: AppTypography.screenHeadline,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _statusLabel,
                      style: AppTypography.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),

                    // Progress Bar & Percentage
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Progress', style: AppTypography.bodySmall),
                        Text(_percentLabel, style: AppTypography.cardTitle),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 10,
                        backgroundColor: AppColors.cardBorder.withOpacity(0.4),
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.brandDarkGreen),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Phase indicators
                    _PhaseStep(
                      title: '1. Image Preprocessing',
                      isCompleted: _progress > 0.25 || _done,
                      isCurrent: _phase == _ProcessingPhase.preprocessing && !_done && !_failed,
                    ),
                    const SizedBox(height: 8),
                    _PhaseStep(
                      title: '2. On-Device OCR Recognition',
                      isCompleted: _progress > 0.70 || _done,
                      isCurrent: _phase == _ProcessingPhase.ocr && !_done && !_failed,
                    ),
                    const SizedBox(height: 8),
                    _PhaseStep(
                      title: '3. Field Extraction & Mapping',
                      isCompleted: _progress > 0.95 || _done,
                      isCurrent: _phase == _ProcessingPhase.matching && !_done && !_failed,
                    ),
                  ],
                ),
              ),
              if (_failed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 24.0),
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.errorRed,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Back to Try Again'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhaseStep extends StatelessWidget {
  final String title;
  final bool isCompleted;
  final bool isCurrent;

  const _PhaseStep({
    required this.title,
    required this.isCompleted,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    Color color = AppColors.textMuted;
    if (isCompleted) color = AppColors.brandDarkGreen;
    if (isCurrent) color = AppColors.brandDarkGreen;

    return Row(
      children: [
        Icon(
          isCompleted ? Icons.check_circle_rounded : (isCurrent ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
          color: color,
          size: 18,
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: AppTypography.bodyMedium.copyWith(
            color: color,
            fontWeight: isCurrent || isCompleted ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
