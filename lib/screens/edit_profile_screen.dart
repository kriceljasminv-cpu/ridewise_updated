import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/local_account.dart';
import '../models/registration_data.dart';
import '../services/account_repository.dart';
import 'change_password_screen.dart';
import 'manage_roles_screen.dart';

class EditProfileScreen extends StatefulWidget {
  final LocalAccount account;
  final AccountRepository repository;
  final ValueChanged<LocalAccount>? onAccountUpdated;

  const EditProfileScreen({
    super.key,
    required this.account,
    required this.repository,
    this.onAccountUpdated,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late LocalAccount _currentAccount;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentAccount = widget.account;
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
                    _pickCoverPhoto(ImageSource.gallery);
                  } else {
                    _pickPhoto(ImageSource.gallery);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF184938)),
                title: Text('Take Photo with Camera', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  if (isCover) {
                    _pickCoverPhoto(ImageSource.camera);
                  } else {
                    _pickPhoto(ImageSource.camera);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickPhoto([ImageSource source = ImageSource.gallery]) async {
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

    setState(() => _isSaving = true);
    try {
      final updated = await widget.repository.uploadAvatar(
        accountId: _currentAccount.id,
        filePath: image.path,
      );
      setState(() {
        _currentAccount = updated;
        _isSaving = false;
      });
      widget.onAccountUpdated?.call(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload image: $e')),
        );
      }
    }
  }

  Future<void> _pickCoverPhoto([ImageSource source = ImageSource.gallery]) async {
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

    setState(() => _isSaving = true);
    try {
      final updated = await widget.repository.uploadCoverPhoto(
        accountId: _currentAccount.id,
        filePath: image.path,
      );
      setState(() {
        _currentAccount = updated;
        _isSaving = false;
      });
      widget.onAccountUpdated?.call(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cover photo updated successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update cover photo: $e')),
        );
      }
    }
  }

  Widget _buildPlaceholder() {
    return Center(
      child: Text(
        _currentAccount.fullName.isNotEmpty ? _currentAccount.fullName[0].toUpperCase() : 'M',
        style: GoogleFonts.manrope(
          fontSize: 36,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF184938),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasFitterRole = _currentAccount.hasRole(AccountRole.fitter);
    final roleLabel = hasFitterRole ? 'Bike Fitter ✓' : _currentAccount.defaultRole.shortLabel;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: const Color(0xFF111827),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Edit Profile',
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Profile Picture Section
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Profile Picture', style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF111827))),
                        TextButton(
                          onPressed: () => _showPhotoOptions(isCover: false),
                          child: Text('Edit', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: const Color(0xFF184938))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: GestureDetector(
                        onTap: () => _showPhotoOptions(isCover: false),
                        child: Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(color: const Color(0xFFE5E7EB), width: 3),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(50),
                            child: _currentAccount.avatarUrl != null
                                ? Image.network(_currentAccount.avatarUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _buildPlaceholder())
                                : _buildPlaceholder(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Cover Photo Section
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Cover Photo', style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF111827))),
                        TextButton(
                          onPressed: () => _showPhotoOptions(isCover: true),
                          child: Text('Edit', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: const Color(0xFF184938))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => _showPhotoOptions(isCover: true),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 140,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFF184938), Color(0xFF2D6A4F)]),
                            image: _currentAccount.coverUrl != null && _currentAccount.coverUrl!.isNotEmpty
                                ? DecorationImage(image: NetworkImage(_currentAccount.coverUrl!), fit: BoxFit.cover)
                                : null,
                          ),
                          child: _currentAccount.coverUrl == null || _currentAccount.coverUrl!.isEmpty
                              ? Center(child: Text('Tap to add cover photo', style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600)))
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Bio Section
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Bio', style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF111827))),
                        TextButton(
                          onPressed: () async {
                            final result = await Navigator.of(context).push<LocalAccount>(
                              MaterialPageRoute(
                                builder: (_) => EditBioScreen(
                                  account: _currentAccount,
                                  repository: widget.repository,
                                ),
                              ),
                            );
                            if (result != null) {
                              setState(() => _currentAccount = result);
                              widget.onAccountUpdated?.call(result);
                            }
                          },
                          child: Text('Edit', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: const Color(0xFF184938))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        _currentAccount.effectiveSpecialty.isNotEmpty
                            ? _currentAccount.effectiveSpecialty
                            : 'Passionate cyclist & weekend explorer.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF4B5563)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Details Section
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Details', style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF111827))),
                        TextButton(
                          onPressed: () async {
                            final result = await Navigator.of(context).push<LocalAccount>(
                              MaterialPageRoute(
                                builder: (_) => EditDetailsScreen(
                                  account: _currentAccount,
                                  repository: widget.repository,
                                ),
                              ),
                            );
                            if (result != null) {
                              setState(() => _currentAccount = result);
                              widget.onAccountUpdated?.call(result);
                            }
                          },
                          child: Text('Edit', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: const Color(0xFF184938))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(Icons.person_outline_rounded, 'Full Name', _currentAccount.fullName),
                    const Divider(height: 24),
                    _buildDetailRow(Icons.alternate_email_rounded, 'Username', '@${_currentAccount.username}'),
                    const Divider(height: 24),
                    _buildDetailRow(Icons.location_on_outlined, 'Address', _currentAccount.effectiveAddress.isNotEmpty ? _currentAccount.effectiveAddress : 'Not specified'),
                    const SizedBox(height: 8),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(20)),
                        child: Text(roleLabel, style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1D5C3A))),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Account Settings Card
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Account Settings', style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF111827))),
                    const SizedBox(height: 16),
                    _buildNavTile(
                      title: 'Manage Roles',
                      subtitle: 'Switch role or apply as Bike Fitter',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ManageRolesScreen(
                              account: _currentAccount,
                              repository: widget.repository,
                              onAccountUpdated: (acc) {
                                setState(() {
                                  _currentAccount = acc;
                                });
                                widget.onAccountUpdated?.call(acc);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildNavTile(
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
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF184938), size: 20),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF6B7280), fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(value, style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF111827), fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNavTile({required String title, required String subtitle, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF111827))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF6B7280))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF), size: 20),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// DEDICATED EDIT BIO SCREEN
// ==========================================
class EditBioScreen extends StatefulWidget {
  final LocalAccount account;
  final AccountRepository repository;

  const EditBioScreen({super.key, required this.account, required this.repository});

  @override
  State<EditBioScreen> createState() => _EditBioScreenState();
}

class _EditBioScreenState extends State<EditBioScreen> {
  late final TextEditingController _bioController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _bioController = TextEditingController(text: widget.account.effectiveSpecialty);
  }

  @override
  void dispose() {
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _saveBio() async {
    setState(() => _isSaving = true);
    try {
      final updated = await widget.repository.updateAccountDetails(
        accountId: widget.account.id,
        specialty: _bioController.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop(updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bio updated successfully!')),
        );
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update bio: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Text('Edit Bio', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _bioController,
              maxLines: 4,
              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF111827)),
              decoration: InputDecoration(
                hintText: 'Passionate cyclist & weekend explorer.',
                contentPadding: const EdgeInsets.all(14),
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF1D5C3A), width: 1.5)),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSaving ? null : _saveBio,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF184938),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: _isSaving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text('Save', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 15)),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// DEDICATED EDIT DETAILS SCREEN
// ==========================================
class EditDetailsScreen extends StatefulWidget {
  final LocalAccount account;
  final AccountRepository repository;

  const EditDetailsScreen({super.key, required this.account, required this.repository});

  @override
  State<EditDetailsScreen> createState() => _EditDetailsScreenState();
}

class _EditDetailsScreenState extends State<EditDetailsScreen> {
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _addressController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(text: widget.account.firstName);
    _lastNameController = TextEditingController(text: widget.account.lastName);
    _usernameController = TextEditingController(text: widget.account.username);
    _addressController = TextEditingController(text: widget.account.effectiveAddress);
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _saveDetails() async {
    final newUsername = _usernameController.text.trim();
    if (newUsername != widget.account.username) {
      final verified = await _showPasswordVerificationDialog();
      if (verified != true) return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = await widget.repository.updateAccountDetails(
        accountId: widget.account.id,
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        username: newUsername,
        completeAddress: _addressController.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop(updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Details updated successfully!')),
        );
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update details: $e')),
        );
      }
    }
  }

  Future<bool?> _showPasswordVerificationDialog() async {
    final passwordController = TextEditingController();
    bool obscure = true;

    return showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text('Verify Password', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Changing your username requires entering your current password for security.',
                style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF6B7280)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: 'Current Password',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setStateDialog(() => obscure = !obscure),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1D5C3A)),
              onPressed: () async {
                final pwd = passwordController.text;
                if (pwd.isEmpty) return;
                try {
                  final isValid = await widget.repository.verifyPassword(
                    accountId: widget.account.id,
                    password: pwd,
                  );
                  if (isValid) {
                    Navigator.of(context).pop(true);
                  } else {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Incorrect password. Please try again.')),
                      );
                    }
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Verification failed: $e')),
                    );
                  }
                }
              },
              child: const Text('Confirm', style: TextStyle(color: Colors.white)),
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
        title: Text('Edit Details', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _firstNameController,
                        decoration: InputDecoration(
                          labelText: 'First Name',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _lastNameController,
                        decoration: InputDecoration(
                          labelText: 'Last Name',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _usernameController,
                  decoration: InputDecoration(
                    labelText: 'Username',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _addressController,
                  decoration: InputDecoration(
                    labelText: 'Complete Address',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _isSaving ? null : _saveDetails,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF184938),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text('Save', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 15)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
