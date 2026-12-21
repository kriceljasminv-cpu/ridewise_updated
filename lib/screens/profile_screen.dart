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
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Text('Profile', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: const Color(0xFF152C22),
        actions: [
          // Settings Gear Icon (Facebook-style Settings menu)
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings & Privacy',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(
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
                      ),
                    ),
                  ),
                  Positioned(
                    top: 110,
                    child: GestureDetector(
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
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Name & Username & Facebook-style Edit Profile Button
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

                  // Facebook-style Address / Location ("Lives in ...")
                  if (_currentAccount.effectiveAddress.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.location_on_rounded, size: 15, color: Color(0xFF6B7280)),
                        const SizedBox(width: 4),
                        Text(
                          'Lives in ${_currentAccount.effectiveAddress}',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: const Color(0xFF4B5563),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Facebook-style "Edit Profile" Button on the profile wall
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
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
                          ).then((_) async {
                            final refreshed = await widget.repository.fetchAccountById(_currentAccount.id);
                            if (refreshed != null && mounted) {
                              setState(() {
                                _currentAccount = refreshed;
                              });
                            }
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF184938),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.edit_outlined, size: 18),
                            const SizedBox(width: 8),
                            Text('Edit Profile', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 14)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Personal Info Card (Intro details: Email, Mobile, Gender, Address)
            _buildInfoCard(),
            const SizedBox(height: 16),

            // User Posts Section (Facebook-style Timeline)
            _buildPostsSection(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('About / Intro', style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w800, color: const Color(0xFF152C22))),
          const SizedBox(height: 16),
          _buildInfoRow(Icons.email_outlined, 'Email', _currentAccount.email),
          const Divider(height: 24),
          _buildInfoRow(Icons.phone_outlined, 'Mobile', _currentAccount.mobileNumber),
          const Divider(height: 24),
          _buildInfoRow(Icons.person_outline, 'Gender', _currentAccount.gender),
          if (_currentAccount.effectiveAddress.isNotEmpty) ...[
            const Divider(height: 24),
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
    if (difference.inDays > 0) return '${difference.inDays}d';
    if (difference.inHours > 0) return '${difference.inHours}h';
    if (difference.inMinutes > 0) return '${difference.inMinutes}m';
    return 'Just now';
  }
}

// ==========================================
// DEDICATED SETTINGS SCREEN (Facebook-style Settings)
// ==========================================
class SettingsScreen extends StatelessWidget {
  final LocalAccount account;
  final AccountRepository repository;
  final ValueChanged<LocalAccount>? onAccountUpdated;

  const SettingsScreen({
    super.key,
    required this.account,
    required this.repository,
    this.onAccountUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final isAdmin = account.isAdmin;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Text('Settings & Privacy', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: const Color(0xFF152C22),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSettingTile(
            icon: Icons.person_outline_rounded,
            title: 'Edit Profile',
            subtitle: 'Update profile details, bio, and photos',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditProfileScreen(
                    account: account,
                    repository: repository,
                    onAccountUpdated: onAccountUpdated,
                  ),
                ),
              ).then((_) async {
                final refreshed = await repository.fetchAccountById(account.id);
                if (refreshed != null && context.mounted) {
                  onAccountUpdated?.call(refreshed);
                }
              });
            },
          ),
          const SizedBox(height: 12),
          _buildSettingTile(
            icon: Icons.manage_accounts_outlined,
            title: 'Manage Roles',
            subtitle: 'Switch role or apply as Bike Fitter',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ManageRolesScreen(
                    account: account,
                    repository: repository,
                    onAccountUpdated: onAccountUpdated,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _buildSettingTile(
            icon: Icons.lock_outline_rounded,
            title: 'Change Password',
            subtitle: 'Update and secure your account password',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChangePasswordScreen(
                    account: account,
                    repository: repository,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _buildSettingTile(
            icon: account.isFaceVerified ? Icons.verified_user_rounded : Icons.security_rounded,
            title: account.isFaceVerified ? 'Identity Verified' : 'Verify Identity',
            subtitle: account.isFaceVerified ? 'Face & ID verification completed ✓' : 'Complete face & ID verification',
            onTap: () {
              if (account.isFaceVerified) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Your account is already fully verified!')),
                );
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FaceVerificationScreen(
                    account: account,
                    onSkip: () => Navigator.of(context).pop(),
                    onVerified: () async {
                      Navigator.of(context).pop();
                      try {
                        await repository.markFaceVerified(account.id);
                        final updated = await repository.fetchAccountById(account.id) ??
                            account.copyWith(faceVerifiedAt: DateTime.now());
                        onAccountUpdated?.call(updated);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Identity verified successfully!')),
                          );
                        }
                      } catch (e) {
                        final updated = account.copyWith(faceVerifiedAt: DateTime.now());
                        onAccountUpdated?.call(updated);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Identity verified locally (Sync error: $e)')),
                          );
                        }
                      }
                    },
                    accountRepository: repository,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _buildSettingTile(
            icon: Icons.person_off_outlined,
            title: 'Deactivate Account',
            subtitle: 'Temporarily disable your account',
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Deactivate Account'),
                  content: const Text('Are you sure you want to deactivate your account? You can reactivate by signing in again.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Deactivate'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                try {
                  await repository.updateAccountDetails(accountId: account.id, accountStatus: 'deactivated');
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account deactivated successfully.')));
                    Navigator.of(context).pop();
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to deactivate: $e')));
                  }
                }
              }
            },
          ),
          const SizedBox(height: 12),
          _buildSettingTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete Account',
            subtitle: 'Permanently remove your account and data',
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete Account'),
                  content: const Text('Are you sure you want to permanently delete your account? This action cannot be undone.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                try {
                  await repository.updateAccountDetails(accountId: account.id, accountStatus: 'deleted');
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account deleted successfully.')));
                    Navigator.of(context).pop();
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
                  }
                }
              }
            },
          ),

          if (isAdmin) ...[
            const SizedBox(height: 24),
            Text('ADMIN TOOLS', style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF1D5C3A), letterSpacing: 0.5)),
            const SizedBox(height: 12),
            _buildSettingTile(
              icon: Icons.verified_user_outlined,
              title: 'Document Verification',
              subtitle: 'Review & approve submitted fitter credentials',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminDocumentVerificationScreen(
                      adminAccount: account,
                      repository: repository,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _buildSettingTile(
              icon: Icons.people_outline_rounded,
              title: 'User Management',
              subtitle: 'Manage active users, roles and account status',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminUserManagementScreen(
                      repository: repository,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _buildSettingTile(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Admin Profile',
              subtitle: 'Manage admin profile and department details',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminProfileScreen(
                      adminAccount: account,
                      repository: repository,
                      onAccountUpdated: onAccountUpdated,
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

  Widget _buildSettingTile({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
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
                      Text(title, style: GoogleFonts.manrope(fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFF152C22))),
                      Text(subtitle, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF6B7280))),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF), size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
