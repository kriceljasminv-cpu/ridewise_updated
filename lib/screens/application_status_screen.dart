import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/fitter_application.dart';
import '../models/local_account.dart';
import '../services/account_repository.dart';
import 'apply_bike_fitter_screen.dart';

class ApplicationStatusScreen extends StatelessWidget {
  final LocalAccount account;
  final FitterApplication? application;
  final AccountRepository repository;

  const ApplicationStatusScreen({
    super.key,
    required this.account,
    this.application,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    final app = application ??
        FitterApplication(
          id: 'app_1',
          accountId: account.id,
          applicantName: account.fullName,
          applicantInitials: 'MC',
          documentName: 'fitter_cert_marcos_chen.pdf',
          documentSize: '2.4 MB',
          submittedAt: DateTime(2026, 12, 23),
          status: 'pending',
        );

    final statusText = app.isVerified
        ? 'Verified'
        : (app.isRejected ? 'Application Rejected' : 'Pending Verification');
    final statusColor = app.isVerified
        ? const Color(0xFF15803D)
        : (app.isRejected ? const Color(0xFFDC2626) : const Color(0xFFB45309));
    final statusBg = app.isVerified
        ? const Color(0xFFDCFCE7)
        : (app.isRejected ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: const Color(0xFF111827),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Application Status',
          style: GoogleFonts.manrope(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: const Color(0xFF111827),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: const Color(0xFFE5E7EB), height: 1.0),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner Box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      app.isVerified
                          ? Icons.check_circle_rounded
                          : (app.isRejected
                              ? Icons.error_rounded
                              : Icons.access_time_filled_rounded),
                      color: statusColor,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusText,
                            style: GoogleFonts.manrope(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Application Submitted on Dec 23, 2026',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: statusColor.withOpacity(0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Card details
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Column(
                  children: [
                    _buildRow('Applied For', app.appliedRole.shortLabel),
                    const SizedBox(height: 14),
                    _buildRow('Document', app.documentName),
                    const SizedBox(height: 14),
                    _buildRow('Estimated Review', '24-48 hours'),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(color: Color(0xFFE5E7EB), height: 1),
                    ),
                    Text(
                      app.isRejected
                          ? 'Reason: ${app.rejectionReason ?? "Incomplete Document"}\n${app.rejectionNotes ?? ""}'
                          : 'Our team is reviewing your documents. You will receive a notification once verified.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF6B7280),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Resubmit Button (if rejected)
              if (app.isRejected) ...[
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => ApplyBikeFitterScreen(
                            account: account,
                            repository: repository,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D5C3A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Resubmit Application',
                      style: GoogleFonts.manrope(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF1D5C3A), width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Return to Profile',
                    style: GoogleFonts.manrope(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1D5C3A),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            color: const Color(0xFF6B7280),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF111827),
          ),
        ),
      ],
    );
  }
}
