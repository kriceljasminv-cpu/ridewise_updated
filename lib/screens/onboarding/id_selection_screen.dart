import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/extracted_id_data.dart';
import '../../services/document_picker_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';
import 'document_capture_screen.dart';
import 'document_processing_screen.dart';

/// ID Autofill Selection Screen (Figma node 5-12020)
class IdSelectionScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final ValueChanged<ExtractedIdData> onAutofillComplete;

  const IdSelectionScreen({
    super.key,
    this.onBack,
    required this.onAutofillComplete,
  });

  @override
  State<IdSelectionScreen> createState() => _IdSelectionScreenState();
}

class _IdSelectionScreenState extends State<IdSelectionScreen> {
  bool _isPickingGallery = false;

  Future<void> _openGallery() async {
    setState(() => _isPickingGallery = true);
    final file = await DocumentPickerService.instance.pickFromGallery();
    if (!mounted) return;
    setState(() => _isPickingGallery = false);

    if (file == null) return;
    await _showReviewThenProcess(file);
  }

  Future<void> _openCamera() async {
    if (!mounted) return;
    final XFile? captured = await Navigator.of(context).push<XFile>(
      MaterialPageRoute(
        builder: (_) => const DocumentCaptureScreen(),
      ),
    );
    if (captured == null || !mounted) return;
    await _processDocument(captured);
  }

  Future<void> _showReviewThenProcess(XFile imageFile) async {
    if (!mounted) return;
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _DocumentReviewScreen(imageFile: imageFile),
      ),
    );
    if (confirmed == true && mounted) {
      await _processDocument(imageFile);
    }
  }

  Future<void> _processDocument(XFile imageFile) async {
    if (!mounted) return;
    final result = await Navigator.of(context).push<ExtractedIdData>(
      MaterialPageRoute(
        builder: (_) => DocumentProcessingScreen(
          imageFile: imageFile,
        ),
      ),
    );
    if (result != null && mounted) {
      widget.onAutofillComplete(result);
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
                onBack: widget.onBack,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    Text('02 / YOUR IDENTITY', style: AppTypography.stepTag),
                    const SizedBox(height: 12),
                    Text('Verify your identity',
                        style: AppTypography.screenHeadline),
                    const SizedBox(height: 10),
                    Text(
                      'Scan or upload a valid government-issued ID to securely autofill your registration.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    _IdOptionCard(
                      key: const Key('id_option_camera'),
                      icon: Icons.camera_alt_outlined,
                      title: 'Capture with camera',
                      subtitle: 'Take a clear photo of your ID card',
                      onTap: _openCamera,
                    ),
                    const SizedBox(height: 14),
                    _IdOptionCard(
                      key: const Key('id_option_gallery'),
                      icon: Icons.photo_library_outlined,
                      title: 'Upload from gallery',
                      subtitle: 'Select an existing photo or scan (.jpg, .png)',
                      isLoading: _isPickingGallery,
                      onTap: _openGallery,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton(
                  key: const Key('id_skip_button'),
                  onPressed: () {
                    widget.onAutofillComplete(ExtractedIdData());
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.brandDarkGreen, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    'Skip for now',
                    style: AppTypography.buttonText.copyWith(color: AppColors.brandDarkGreen),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IdOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isLoading;

  const _IdOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.badgeBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.brandDarkGreen, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.cardTitle),
                    const SizedBox(height: 3),
                    Text(subtitle, style: AppTypography.bodySmall),
                  ],
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.brandDarkGreen,
                  ),
                )
              else
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textMuted, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentReviewScreen extends StatelessWidget {
  final XFile imageFile;
  const _DocumentReviewScreen({required this.imageFile});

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
                onBack: () => Navigator.of(context).pop(false),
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
                    Text('OPTIONAL / ID AUTOFILL', style: AppTypography.stepTag),
                    const SizedBox(height: 10),
                    Text('Review your capture',
                        style: AppTypography.screenHeadline),
                    const SizedBox(height: 8),
                    Text(
                      'Check that your ID details are readable before extracting your information.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(imageFile.path, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        children: [
                          _CheckItem('All four corners are visible'),
                          const SizedBox(height: 10),
                          _CheckItem('Photo and text are readable'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  PrimaryButton(
                    key: const Key('id_confirm_button'),
                    label: 'Confirm and extract',
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton(
                      key: const Key('id_retake_button'),
                      onPressed: () => Navigator.of(context).pop(false),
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckItem extends StatelessWidget {
  final String text;
  const _CheckItem(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle_rounded,
            color: AppColors.brandDarkGreen, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: AppTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ),
      ],
    );
  }
}
