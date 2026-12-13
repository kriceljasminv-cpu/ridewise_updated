import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/fitter_application.dart';
import '../models/local_account.dart';
import '../models/registration_data.dart';
import '../services/account_repository.dart';
import 'application_status_screen.dart';
import 'apply_bike_fitter_screen.dart';

class ManageRolesScreen extends StatefulWidget {
  final LocalAccount account;
  final AccountRepository repository;
  final ValueChanged<LocalAccount>? onAccountUpdated;

  const ManageRolesScreen({
    super.key,
    required this.account,
    required this.repository,
    this.onAccountUpdated,
  });

  @override
  State<ManageRolesScreen> createState() => _ManageRolesScreenState();
}

class _ManageRolesScreenState extends State<ManageRolesScreen> {
  late LocalAccount _account;
  FitterApplication? _application;
  bool _isLoadingApp = true;

  @override
  void initState() {
    super.initState();
    _account = widget.account;
    _loadApplication();
  }

  Future<void> _loadApplication() async {
    try {
      final app = await widget.repository.fetchFitterApplication(_account.id);
      if (mounted) {
        setState(() {
          _application = app;
          _isLoadingApp = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingApp = false);
      }
    }
  }

  Future<void> _switchRole(AccountRole targetRole) async {
    try {
      final updated = await widget.repository.upgradeAccountRoles(
        accountId: _account.id,
        targetRoles: [targetRole],
      );
      setState(() {
        _account = updated;
      });
      widget.onAccountUpdated?.call(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Switched role to ${targetRole.shortLabel}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not switch role: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCyclistActive = _account.hasRole(AccountRole.cyclist);
    final isAspirantActive = _account.isAspirantOnly;
    final isFitterActive = _account.hasRole(AccountRole.fitter);
    final isPending = _application?.isPending ?? false;
    final bool hasCyclistOrFitter = isCyclistActive || isFitterActive;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: const Color(0xFF111827),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Manage Roles',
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Manage Roles',
                style: GoogleFonts.manrope(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Manage your active roles or apply for specialized roles.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 24),

              // Card 1: Cyclist
              _buildRoleCard(
                title: 'Cyclist',
                description: 'Start local cycling tracking & community',
                isActive: isCyclistActive && !isFitterActive,
                activeBgColor: const Color(0xFFEFF8F2),
                activeBorderColor: const Color(0xFFA7F3D0),
                buttonLabel: (isCyclistActive && !isFitterActive)
                    ? 'Active Role ✓'
                    : 'Switch Role',
                isPrimaryButton: isCyclistActive && !isFitterActive,
                onPressed: (isCyclistActive && !isFitterActive)
                    ? null
                    : () => _switchRole(AccountRole.cyclist),
              ),
              const SizedBox(height: 16),

              // Card 2: Aspirant
              _buildRoleCard(
                title: 'Aspirant',
                description: 'In search of bike setup & fit recommendations',
                isActive: isAspirantActive,
                activeBgColor: const Color(0xFFEFF8F2),
                activeBorderColor: const Color(0xFFA7F3D0),
                buttonLabel: isAspirantActive
                    ? 'Active Role ✓'
                    : (hasCyclistOrFitter ? 'Unavailable' : 'Switch Role'),
                isPrimaryButton: isAspirantActive,
                footerText: hasCyclistOrFitter && !isAspirantActive
                    ? 'Cannot switch to Aspirant while Cyclist or Bike Fitter is active'
                    : null,
                onPressed: (isAspirantActive || hasCyclistOrFitter)
                    ? null
                    : () => _switchRole(AccountRole.aspirant),
              ),
              const SizedBox(height: 16),

              // Card 3: Bike Fitter
              _buildRoleCard(
                title: 'Bike Fitter',
                description: 'Professional fitting studio & analysis',
                isActive: isFitterActive,
                activeBgColor: const Color(0xFFEFF8F2),
                activeBorderColor: const Color(0xFFA7F3D0),
                buttonLabel: isFitterActive
                    ? 'Active Role ✓'
                    : (isPending
                        ? 'Pending Verification'
                        : 'Apply as Bike Fitter ->'),
                isPrimaryButton: isFitterActive || !isPending,
                hasArrow: !isFitterActive && !isPending,
                footerText: isFitterActive ? null : 'Requires document verification',
                onPressed: () {
                  if (isFitterActive) return;
                  if (isPending) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ApplicationStatusScreen(
                          account: _account,
                          application: _application,
                          repository: widget.repository,
                        ),
                      ),
                    );
                  } else {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ApplyBikeFitterScreen(
                          account: _account,
                          repository: widget.repository,
                          onSubmitted: (app) {
                            setState(() {
                              _application = app;
                            });
                          },
                        ),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 32),

              // Bottom Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF1D5C3A), width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Back to Profile',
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

  Widget _buildRoleCard({
    required String title,
    required String description,
    required bool isActive,
    required Color activeBgColor,
    required Color activeBorderColor,
    required String buttonLabel,
    required bool isPrimaryButton,
    bool hasArrow = false,
    String? footerText,
    VoidCallback? onPressed,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: isActive ? activeBgColor : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? activeBorderColor : const Color(0xFFE5E7EB),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.manrope(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: isPrimaryButton
                ? ElevatedButton(
                    onPressed: onPressed,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D5C3A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          buttonLabel,
                          style: GoogleFonts.manrope(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (hasArrow) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward_rounded, size: 16),
                        ],
                      ],
                    ),
                  )
                : OutlinedButton(
                    onPressed: onPressed,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1D5C3A), width: 1.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      buttonLabel,
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1D5C3A),
                      ),
                    ),
                  ),
          ),
          if (footerText != null) ...[
            const SizedBox(height: 8),
            Center(
              child: Text(
                footerText,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
