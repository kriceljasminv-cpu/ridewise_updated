import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/community_post.dart';
import '../models/local_account.dart';
import '../models/registration_data.dart';
import '../services/account_repository.dart';
import '../widgets/home/post_comments_view.dart';
import '../widgets/home/video_post_player.dart';
import 'admin/admin_document_verification_screen.dart';
import 'admin/admin_profile_screen.dart';
import 'admin/admin_user_management_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'manage_roles_screen.dart';
import 'onboarding/face_verification_screen.dart';

class ProfileScreen extends StatefulWidget {
  final LocalAccount account;
  final AccountRepository repository;
  final Function(LocalAccount)? onAccountUpdated;

  const ProfileScreen({
    super.key,
    required this.account,
    required this.repository,
    this.onAccountUpdated,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late LocalAccount _currentAccount;
  bool _isUploading = false;
  List<CommunityPost> _userPosts = [];
  bool _isLoadingPosts = true;

  @override
  void initState() {
    super.initState();
    _currentAccount = widget.account;
    _loadUserPosts();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadUserPosts();
  }

  Future<void> _loadUserPosts() async {
    setState(() => _isLoadingPosts = true);
    try {
      final posts = await widget.repository.fetchUserPosts(_currentAccount.id);
      if (mounted) {
        setState(() {
          _userPosts = posts;
          _isLoadingPosts = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingPosts = false);
      }
    }
  }

  Future<void> _toggleUpvote(CommunityPost post) async {
    setState(() {
      if (post.isUpvoted) {
        post.upvotes = (post.upvotes - 1).clamp(0, 999999);
        post.isUpvoted = false;
      } else {
        post.upvotes += 1;
        post.isUpvoted = true;
      }
    });
    try {
      await widget.repository.toggleUpvote(post.id);
    } catch (_) {
      if (mounted) {
        setState(() {
          if (post.isUpvoted) {
            post.upvotes = (post.upvotes - 1).clamp(0, 999999);
            post.isUpvoted = false;
          } else {
            post.upvotes += 1;
            post.isUpvoted = true;
          }
        });
      }
    }
  }

  void _showPhotoOptions({required bool isCover}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isCover ? 'Change Cover Photo' : 'Change Profile Picture',
                style: GoogleFonts.manrope(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF184938)),
                title: Text('Choose from Gallery', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  if (isCover) {
                    _pickAndUploadCover(ImageSource.gallery);
                  } else {
                    _pickAndUploadImage(ImageSource.gallery);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF184938)),
                title: Text('Take Photo with Camera', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  if (isCover) {
                    _pickAndUploadCover(ImageSource.camera);
                  } else {
                    _pickAndUploadImage(ImageSource.camera);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadImage([ImageSource source = ImageSource.gallery]) async {
    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Camera permission is required to take photos.')),
          );
        }
        return;
      }
    }
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 75,
    );

    if (image == null) return;

    setState(() => _isUploading = true);

    try {
      final updated = await widget.repository.uploadAvatar(
        accountId: _currentAccount.id,
        filePath: image.path,
      );

      setState(() {
        _currentAccount = updated;
      });

      widget.onAccountUpdated?.call(updated);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _pickAndUploadCover([ImageSource source = ImageSource.gallery]) async {
    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Camera permission is required to take photos.')),
          );
        }
        return;
      }
    }
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 512,
      imageQuality: 75,
    );

    if (image == null) return;

    setState(() => _isUploading = true);

    try {
      final updated = await widget.repository.uploadCoverPhoto(
        accountId: _currentAccount.id,
        filePath: image.path,
      );

      setState(() {
        _currentAccount = updated;
      });

      widget.onAccountUpdated?.call(updated);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cover photo updated successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update cover photo: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  void _showImageViewer(BuildContext context, String? imageUrl, String title) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: imageUrl != null && imageUrl.isNotEmpty
                  ? InteractiveViewer(
                      child: Image.network(
                        imageUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Center(
                          child: Text(
                            'Failed to load $title',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Text(
                        'No $title available',
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              top: 45,
              left: 20,
              child: Text(
                title,
                style: GoogleFonts.manrope(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _currentAccount.isAdmin;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Text('Profile', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: const Color(0xFF152C22),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Profile',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditProfileScreen(
                    account: _currentAccount,
                    repository: widget.repository,
                    onAccountUpdated: (updated) {
                      setState(() {
                        _currentAccount = updated;
                      });
                      widget.onAccountUpdated?.call(updated);
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cover Photo & Overlapping Avatar Header
            SizedBox(
              height: 215,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 160,
                    child: GestureDetector(
                      onTap: () => _showImageViewer(context, _currentAccount.coverUrl, 'Cover Photo'),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF184938), Color(0xFF2D6A4F)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          image: _currentAccount.coverUrl != null && _currentAccount.coverUrl!.isNotEmpty
                              ? DecorationImage(
                                  image: NetworkImage(_currentAccount.coverUrl!),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: InkWell(
                                onTap: () => _showPhotoOptions(isCover: true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.camera_alt, color: Colors.white, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Edit cover',
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 110,
                    child: Stack(
                      children: [
                        GestureDetector(
                          onTap: () => _showImageViewer(context, _currentAccount.avatarUrl, 'Profile Picture'),
                          child: Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFEEF5EF),
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.15),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(52),
                              child: _currentAccount.avatarUrl != null
                                  ? Image.network(
                                      _currentAccount.avatarUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => _buildPlaceholder(),
                                    )
                                  : _buildPlaceholder(),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GestureDetector(
                            onTap: _isUploading ? null : () => _showPhotoOptions(isCover: false),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFF184938),
                                shape: BoxShape.circle,
                              ),
                              child: _isUploading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Name & Username
            Center(
              child: Column(
                children: [
                  Text(
                    _currentAccount.fullName.isNotEmpty ? _currentAccount.fullName : 'Marcus Chen',
                    style: GoogleFonts.manrope(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${_currentAccount.username}',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF5E7065),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Role & Verification badges
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _currentAccount.hasRole(AccountRole.fitter)
                              ? 'Bike Fitter ✓'
                              : _currentAccount.defaultRole.shortLabel,
                          style: GoogleFonts.manrope(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1D5C3A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: _currentAccount.isFaceVerified
                              ? const Color(0xFFE0F2FE)
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _currentAccount.isFaceVerified ? 'Verified ✓' : 'Unverified',
                          style: GoogleFonts.manrope(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _currentAccount.isFaceVerified
                                ? const Color(0xFF0369A1)
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Bio / About Me
                  if (_currentAccount.effectiveSpecialty.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        _currentAccount.effectiveSpecialty,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Main Actions Menu Card
            _buildActionMenuCard(isAdmin),
            const SizedBox(height: 16),

            // Personal Info Card
            _buildInfoCard(),
            const SizedBox(height: 16),

            // User Posts Section (Facebook style)
            _buildPostsSection(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    ); // End of profile screen body
  }

  Widget _buildPlaceholder() {
    return Center(
      child: Text(
        _currentAccount.fullName.isNotEmpty ? _currentAccount.fullName[0].toUpperCase() : 'M',
        style: GoogleFonts.manrope(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF184938),
        ),
      ),
    );
  }

  Widget _buildActionMenuCard(bool isAdmin) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildMenuRow(
            icon: Icons.person_outline_rounded,
            title: 'Edit Profile',
            subtitle: 'Update profile details and fitting specialty',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditProfileScreen(
                    account: _currentAccount,
                    repository: widget.repository,
                    onAccountUpdated: (updated) {
                      setState(() {
                        _currentAccount = updated;
                      });
                      widget.onAccountUpdated?.call(updated);
                    },
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1, indent: 56, endIndent: 20),
          _buildMenuRow(
            icon: Icons.manage_accounts_outlined,
            title: 'Manage Roles',
            subtitle: 'Switch role or apply as Bike Fitter',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ManageRolesScreen(
                    account: _currentAccount,
                    repository: widget.repository,
                    onAccountUpdated: (updated) {
                      setState(() {
                        _currentAccount = updated;
                      });
                      widget.onAccountUpdated?.call(updated);
                    },
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1, indent: 56, endIndent: 20),
          _buildMenuRow(
            icon: Icons.lock_outline_rounded,
            title: 'Change Password',
            subtitle: 'Update and secure your account password',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChangePasswordScreen(
                    account: _currentAccount,
                    repository: widget.repository,
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1, indent: 56, endIndent: 20),
          _buildMenuRow(
            icon: _currentAccount.isFaceVerified
                ? Icons.verified_user_rounded
                : Icons.security_rounded,
            title: _currentAccount.isFaceVerified
                ? 'Identity Verified'
                : 'Verify Identity',
            subtitle: _currentAccount.isFaceVerified
                ? 'Face & ID verification completed ✓'
                : 'Complete face & ID verification for trusted status',
            onTap: () {
              if (_currentAccount.isFaceVerified) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Your account is already fully verified!')),
                );
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FaceVerificationScreen(
                    account: _currentAccount,
                    onSkip: () => Navigator.of(context).pop(),
                    onVerified: () async {
                      Navigator.of(context).pop();
                      try {
                        await widget.repository.markFaceVerified(_currentAccount.id);
                        final updated = await widget.repository.fetchAccountById(_currentAccount.id) ??
                            _currentAccount.copyWith(faceVerifiedAt: DateTime.now());
                        setState(() {
                          _currentAccount = updated;
                        });
                        widget.onAccountUpdated?.call(updated);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Identity verified successfully!')),
                          );
                        }
                      } catch (e) {
                        final updated = _currentAccount.copyWith(faceVerifiedAt: DateTime.now());
                        setState(() {
                          _currentAccount = updated;
                        });
                        widget.onAccountUpdated?.call(updated);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Identity verified locally (Sync error: $e)')),
                          );
                        }
                      }
                    },
                    accountRepository: widget.repository,
                  ),
                ),
              );
            },
          ),

          // Admin Tools Section (Only for Admins)
          if (isAdmin) ...[
            const Divider(height: 1),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              color: const Color(0xFFF9FAFB),
              child: Text(
                'ADMIN TOOLS',
                style: GoogleFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1D5C3A),
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const Divider(height: 1),
            _buildMenuRow(
              icon: Icons.verified_user_outlined,
              title: 'Document Verification',
              subtitle: 'Review & approve submitted fitter credentials',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminDocumentVerificationScreen(
                      adminAccount: _currentAccount,
                      repository: widget.repository,
                    ),
                  ),
                );
              },
            ),
            const Divider(height: 1, indent: 56, endIndent: 20),
            _buildMenuRow(
              icon: Icons.people_outline_rounded,
              title: 'User Management',
              subtitle: 'Manage active users, roles and account status',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminUserManagementScreen(
                      repository: widget.repository,
                    ),
                  ),
                );
              },
            ),
            const Divider(height: 1, indent: 56, endIndent: 20),
            _buildMenuRow(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Admin Profile',
              subtitle: 'Manage admin profile and department details',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminProfileScreen(
                      adminAccount: _currentAccount,
                      repository: widget.repository,
                      onAccountUpdated: (updated) {
                        setState(() {
                          _currentAccount = updated;
                        });
                        widget.onAccountUpdated?.call(updated);
                      },
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMenuRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF1D5C3A), size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.manrope(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF9CA3AF),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildInfoRow(Icons.email_outlined, 'Email', _currentAccount.email),
          const Divider(height: 32),
          _buildInfoRow(Icons.phone_outlined, 'Mobile', _currentAccount.mobileNumber),
          const Divider(height: 32),
          _buildInfoRow(Icons.person_outline, 'Gender', _currentAccount.gender),
          if (_currentAccount.effectiveAddress.isNotEmpty) ...[
            const Divider(height: 32),
            _buildInfoRow(Icons.location_on_outlined, 'Address', _currentAccount.effectiveAddress),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF8A998E), size: 22),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF8A998E),
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 15,
                color: const Color(0xFF152C22),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPostsSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Posts',
                style: GoogleFonts.manrope(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF152C22),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 18, color: Color(0xFF184938)),
                tooltip: 'Refresh posts',
                onPressed: _loadUserPosts,
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
              ),
              const Spacer(),
              Text(
                '${_userPosts.length} posts',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF75877C),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingPosts)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: CircularProgressIndicator(color: Color(0xFF184938)),
              ),
            )
          else if (_userPosts.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5EBE6)),
              ),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.article_outlined, size: 48, color: Color(0xFF9CA3AF)),
                    const SizedBox(height: 8),
                    Text(
                      'No posts yet',
                      style: GoogleFonts.manrope(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Posts shared by this user will appear here.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF75877C),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _userPosts.length,
              itemBuilder: (context, index) {
                final post = _userPosts[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE5EBE6)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PostCommentsView(
                                postId: post.id,
                                communityId: post.communityId,
                                communityName: post.communityName,
                                authorUsername: post.authorUsername,
                                author: post.authorName,
                                timeAgo: _getTimeAgo(post.createdAt),
                                title: post.title,
                                bodyText: post.bodyText,
                                imageUrl: post.imageUrl,
                                postType: post.postType,
                                linkUrl: post.linkUrl,
                                pollOptions: post.pollOptions,
                                pollResults: post.pollResults,
                                userPollVote: post.userPollVote,
                                initialUpvotes: post.upvotes,
                                initialCommentsCount: post.commentsCount,
                                onBack: () => Navigator.of(context).pop(),
                              ),
                            ),
                          ).then((_) {
                            _loadUserPosts();
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF184938),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.directions_bike_rounded, size: 14, color: Colors.white),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    post.communityName.startsWith('c/') ? post.communityName : 'c/${post.communityName}',
                                    style: GoogleFonts.manrope(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF152C22),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    _getTimeAgo(post.createdAt),
                                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF75877C)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                post.title,
                                style: GoogleFonts.manrope(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF152C22),
                                ),
                              ),
                              if (post.bodyText != null && post.bodyText!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  post.bodyText!,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: const Color(0xFF5E7065),
                                  ),
                                ),
                              ],
                              if (post.imageUrl != null && post.imageUrl!.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: post.postType == 'video'
                                      ? SizedBox(
                                          height: 180,
                                          width: double.infinity,
                                          child: VideoPostPlayer(videoUrl: post.imageUrl!),
                                        )
                                      : Image.network(
                                          post.imageUrl!,
                                          height: 180,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                        ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: () => _toggleUpvote(post),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              post.isUpvoted ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                                              size: 16,
                                              color: post.isUpvoted ? const Color(0xFF184938) : const Color(0xFF75877C),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${post.upvotes}',
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: post.isUpvoted ? const Color(0xFF184938) : const Color(0xFF5E7065),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Row(
                                    children: [
                                      const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: Color(0xFF75877C)),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${post.commentsCount}',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF5E7065),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Text(
                                    'Tap to view',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF184938),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  String _getTimeAgo(DateTime dateTime) {
    final difference = DateTime.now().difference(dateTime);
    if (difference.inDays > 365) {
      return '${(difference.inDays / 365).floor()}y';
    } else if (difference.inDays > 30) {
      return '${(difference.inDays / 30).floor()}mo';
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m';
    } else {
      return 'Just now';
    }
  }
}
