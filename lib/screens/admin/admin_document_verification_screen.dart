import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/fitter_application.dart';
import '../../models/local_account.dart';
import '../../services/account_repository.dart';
import 'admin_application_details_screen.dart';

class AdminDocumentVerificationScreen extends StatefulWidget {
  final LocalAccount adminAccount;
  final AccountRepository repository;
  final VoidCallback? onLogout;

  const AdminDocumentVerificationScreen({
    super.key,
    required this.adminAccount,
    required this.repository,
    this.onLogout,
  });

  @override
  State<AdminDocumentVerificationScreen> createState() =>
      _AdminDocumentVerificationScreenState();
}

class _AdminDocumentVerificationScreenState
    extends State<AdminDocumentVerificationScreen> {
  int _selectedTabIndex = 0; // 0: Pending, 1: Verified, 2: Rejected
  List<FitterApplication> _allApplications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadApplications();
  }

  Future<void> _loadApplications() async {
    try {
      final apps = await widget.repository.fetchAllFitterApplications();
      if (mounted) {
        setState(() {
          _allApplications = apps;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<FitterApplication> get _filteredApplications {
    if (_selectedTabIndex == 0) {
      return _allApplications.where((a) => a.isPending).toList();
    } else if (_selectedTabIndex == 1) {
      return _allApplications.where((a) => a.isVerified).toList();
    } else {
      return _allApplications.where((a) => a.isRejected).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = _allApplications.where((a) => a.isPending).length;
    final verifiedCount = _allApplications.where((a) => a.isVerified).length;
    final rejectedCount = _allApplications.where((a) => a.isRejected).length;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: const Color(0xFF111827),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Document Verification',
          style: GoogleFonts.manrope(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: const Color(0xFF111827),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 22),
            color: const Color(0xFF111827),
            onPressed: widget.onLogout ?? () => Navigator.of(context).pop(),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: const Color(0xFFE5E7EB), height: 1.0),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Tabs Bar
            Container(
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1.0),
                ),
              ),
              child: Row(
                children: [
                  _buildTabItem(0, 'Pending ($pendingCount)'),
                  _buildTabItem(1, 'Verified ($verifiedCount)'),
                  _buildTabItem(2, 'Rejected ($rejectedCount)'),
                ],
              ),
            ),

            // List of applications
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF1D5C3A)),
                    )
                  : _filteredApplications.isEmpty
                      ? Center(
                          child: Text(
                            'No applications found',
                            style: GoogleFonts.inter(
                              color: const Color(0xFF6B7280),
                              fontSize: 14,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: _filteredApplications.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final app = _filteredApplications[index];
                            return _buildApplicationCard(app);
                          },
                        ),
            ),

            // Bottom action button
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    if (_filteredApplications.isNotEmpty) {
                      _openDetails(_filteredApplications.first);
                    }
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
                    'Review & Approve',
                    style: GoogleFonts.manrope(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(int index, String label) {
    final isSelected = _selectedTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTabIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? const Color(0xFF1D5C3A) : Colors.transparent,
                width: 2.0,
              ),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? const Color(0xFF1D5C3A)
                  : const Color(0xFF6B7280),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildApplicationCard(FitterApplication app) {
    final statusColor = app.isVerified
        ? const Color(0xFF15803D)
        : (app.isRejected ? const Color(0xFFDC2626) : const Color(0xFFB45309));
    final statusBg = app.isVerified
        ? const Color(0xFFDCFCE7)
        : (app.isRejected ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7));
    final statusText = app.isVerified
        ? 'Verified'
        : (app.isRejected ? 'Rejected' : 'Pending');

    final submittedDateStr = 'Applied Dec ${app.submittedAt.day}';

    return InkWell(
      onTap: () => _openDetails(app),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            // Avatar Circle
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFE8F5E9),
              ),
              child: Center(
                child: Text(
                  app.applicantInitials,
                  style: GoogleFonts.manrope(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1D5C3A),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.applicantName,
                    style: GoogleFonts.manrope(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    submittedDateStr,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),

            // Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                statusText,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetails(FitterApplication app) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminApplicationDetailsScreen(
          application: app,
          repository: widget.repository,
          onStatusUpdated: (updatedApp) {
            _loadApplications();
          },
        ),
      ),
    );
  }
}
