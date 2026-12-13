import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/local_account.dart';
import '../../models/registration_data.dart';
import '../../services/account_repository.dart';
import 'admin_edit_user_account_screen.dart';

class AdminUserManagementScreen extends StatefulWidget {
  final AccountRepository repository;

  const AdminUserManagementScreen({
    super.key,
    required this.repository,
  });

  @override
  State<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState
    extends State<AdminUserManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All'; // 'All', 'Cyclists', 'Fitters', 'Aspirants'
  List<LocalAccount> _allUsers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    try {
      final users = await widget.repository.fetchAllAccounts();
      if (mounted) {
        setState(() {
          _allUsers = users.isNotEmpty ? users : _getDefaultDemoUsers();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _allUsers = _getDefaultDemoUsers();
          _isLoading = false;
        });
      }
    }
  }

  List<LocalAccount> _getDefaultDemoUsers() {
    final now = DateTime.now();
    return [
      LocalAccount(
        id: 'acc_marcus_chen',
        firstName: 'Marcus',
        lastName: 'Chen',
        username: 'marcuschen',
        email: 'marcus.chen@example.com',
        mobileNumber: '09171234567',
        dateOfBirth: DateTime(1992, 5, 14),
        gender: 'Man',
        createdAt: now,
        roles: const [AccountRole.fitter, AccountRole.cyclist],
        completeAddress: '450 Market St, San Francisco, CA',
        bikeFittingSpecialty: 'Road, Triathlon & 3D Motion Fit',
      ),
      LocalAccount(
        id: 'acc_alex_morgan',
        firstName: 'Alex',
        lastName: 'Morgan',
        username: 'alexmorgan',
        email: 'alex.morgan@example.com',
        mobileNumber: '09181234567',
        dateOfBirth: DateTime(1995, 8, 22),
        gender: 'Non-binary',
        createdAt: now,
        roles: const [AccountRole.cyclist],
      ),
      LocalAccount(
        id: 'acc_jamie_reyes',
        firstName: 'Jamie',
        lastName: 'Reyes',
        username: 'jamiereyes',
        email: 'jamie.reyes@example.com',
        mobileNumber: '09191234567',
        dateOfBirth: DateTime(1998, 11, 3),
        gender: 'Woman',
        createdAt: now,
        roles: const [AccountRole.aspirant],
      ),
    ];
  }

  List<LocalAccount> get _filteredUsers {
    final query = _searchController.text.trim().toLowerCase();
    return _allUsers.where((user) {
      final matchesQuery = query.isEmpty ||
          user.fullName.toLowerCase().contains(query) ||
          user.username.toLowerCase().contains(query) ||
          user.email.toLowerCase().contains(query);

      bool matchesRole = true;
      if (_selectedFilter == 'Cyclists') {
        matchesRole = user.hasRole(AccountRole.cyclist);
      } else if (_selectedFilter == 'Fitters') {
        matchesRole = user.hasRole(AccountRole.fitter);
      } else if (_selectedFilter == 'Aspirants') {
        matchesRole = user.hasRole(AccountRole.aspirant);
      }

      return matchesQuery && matchesRole;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: const Color(0xFF111827),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'User Management',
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
        child: Column(
          children: [
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
              child: Column(
                children: [
                  // Search Input
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: GoogleFonts.inter(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search users...',
                      hintStyle: GoogleFonts.inter(
                        color: const Color(0xFF9CA3AF),
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF9CA3AF),
                        size: 20,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      filled: true,
                      fillColor: Colors.white,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                            color: Color(0xFF1D5C3A), width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip('All'),
                        const SizedBox(width: 8),
                        _buildFilterChip('Cyclists'),
                        const SizedBox(width: 8),
                        _buildFilterChip('Fitters'),
                        const SizedBox(width: 8),
                        _buildFilterChip('Aspirants'),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // User List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF1D5C3A)),
                    )
                  : _filteredUsers.isEmpty
                      ? Center(
                          child: Text(
                            'No users found',
                            style: GoogleFonts.inter(
                              color: const Color(0xFF6B7280),
                              fontSize: 14,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: _filteredUsers.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final user = _filteredUsers[index];
                            return _buildUserCard(user);
                          },
                        ),
            ),

            // Bottom Action Button
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Displaying all registered users.')),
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
                    'Manage All Users',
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

  Widget _buildFilterChip(String label) {
    final isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1D5C3A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF1D5C3A) : const Color(0xFFD1D5DB),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF374151),
          ),
        ),
      ),
    );
  }

  Widget _buildUserCard(LocalAccount user) {
    final initials = (user.firstName.isNotEmpty ? user.firstName[0] : '') +
        (user.lastName.isNotEmpty ? user.lastName[0] : '');

    String roleDisplay = 'Cyclist';
    if (user.hasRole(AccountRole.fitter)) {
      roleDisplay = 'Bike Fitter';
    } else if (user.isAspirantOnly) {
      roleDisplay = 'Aspirant';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          // Initials Avatar
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFE8F5E9),
            ),
            child: Center(
              child: Text(
                initials.isNotEmpty ? initials : 'U',
                style: GoogleFonts.manrope(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1D5C3A),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Name and Role
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: GoogleFonts.manrope(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  roleDisplay,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),

          // Edit Button
          SizedBox(
            height: 36,
            child: OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminEditUserAccountScreen(
                      userAccount: user,
                      repository: widget.repository,
                      onUserUpdated: (updated) {
                        _loadUsers();
                      },
                    ),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFD1D5DB)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: Text(
                'Edit',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF111827),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
