import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/local_account.dart';
import '../../models/professional_document.dart';
import '../../models/registration_data.dart';
import '../../models/community_post.dart';
import '../../models/community_comment.dart';
import '../../models/fitter_application.dart';
import '../../utils/philippine_phone_utils.dart';
import '../account_repository.dart';
import '../local_account_service.dart';
import 'supabase_error_mapper.dart';

class SupabaseAccountRepository
    implements RegistrationAvailabilityChecker, AccountRepository {
  static const String fitterDocumentsBucket = 'fitter-documents';
  static const String fullProfileSelect = '*, user_roles(role), aspirant_profiles(*), cyclist_profiles(*), bicycle_fitter_profiles(*), professional_documents(*)';

  final SupabaseClient client;

  SupabaseAccountRepository({required this.client});

  @override
  Future<DuplicateAccountFields> checkDuplicateRegistrationFields({
    required String username,
    required String email,
    required String mobileNumber,
  }) async {
    final normalizedUsername = _normalizeUsername(username);
    final trimmedEmail = email.trim().toLowerCase();
    final normalizedMobile =
        PhilippinePhoneUtils.normalizeForStorage(mobileNumber);

    try {
      final raw = await client.rpc(
        'check_registration_availability',
        params: {
          'p_username': normalizedUsername,
          'p_email': trimmedEmail,
          'p_mobile': normalizedMobile,
        },
      );

      final map = raw is Map<String, dynamic>
          ? raw
          : (raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{});

      final usernameTaken = map['username_taken'] == true;
      final emailTaken = map['email_taken'] == true;
      final mobileTaken = map['mobile_taken'] == true;

      return DuplicateAccountFields(
        usernameError: usernameTaken
            ? 'That username is already registered. Please choose another.'
            : null,
        emailError: emailTaken
            ? 'An account with this email address already exists.'
            : null,
        mobileNumberError: mobileTaken
            ? 'An account with this mobile number already exists.'
            : null,
      );
    } catch (_) {
      return const DuplicateAccountFields();
    }
  }

  @override
  Future<LocalAccount?> fetchAccountById(String accountId) async {
    if (accountId.trim().isEmpty) return null;

    try {
      final data = await client
          .from('profiles')
          .select(fullProfileSelect)
          .eq('id', accountId)
          .maybeSingle();

      if (data == null) return null;

      return _mapProfileToAccount(data);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> searchUsers(String query) async {
    if (query.trim().isEmpty) return [];

    try {
      final currentUserId = client.auth.currentUser?.id;
      
      var profileQuery = client
          .from('profiles')
          .select(fullProfileSelect);
      
      if (currentUserId != null) {
        profileQuery = profileQuery.neq('id', currentUserId);
      }
      
      final profiles = await profileQuery
          .or('first_name.ilike.%$query%,last_name.ilike.%$query%,username.ilike.%$query%')
          .limit(20);

      return profiles.map((p) => _mapProfileToAccount(p)).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> fetchRecentUsers({int limit = 10}) async {
    try {
      final currentUserId = client.auth.currentUser?.id;
      
      var profileQuery = client
          .from('profiles')
          .select(fullProfileSelect);
      
      if (currentUserId != null) {
        profileQuery = profileQuery.neq('id', currentUserId);
      }
      
      final profiles = await profileQuery
          .order('created_at', ascending: false)
          .limit(limit);

      return profiles.map((p) => _mapProfileToAccount(p)).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  LocalAccount _mapProfileToAccount(Map<String, dynamic> data) {
    final roleRows = _toSafeList(data['user_roles']);
    final aspirantProfiles = _toSafeList(data['aspirant_profiles']);
    final cyclistProfiles = _toSafeList(data['cyclist_profiles']);
    final fitterProfiles = _toSafeList(data['bicycle_fitter_profiles']);
    final documentRows = _toSafeList(data['professional_documents']);

    return hydrateAccountFromRows(
      profile: data,
      roleRows: roleRows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      aspirantRow: aspirantProfiles.isNotEmpty && aspirantProfiles.first is Map
          ? Map<String, dynamic>.from(aspirantProfiles.first as Map)
          : null,
      cyclistRow: cyclistProfiles.isNotEmpty && cyclistProfiles.first is Map
          ? Map<String, dynamic>.from(cyclistProfiles.first as Map)
          : null,
      fitterRow: fitterProfiles.isNotEmpty && fitterProfiles.first is Map
          ? Map<String, dynamic>.from(fitterProfiles.first as Map)
          : null,
      documentRows: documentRows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }

  /// Exposed for testing purposes to verify hydration robustness
  LocalAccount mapProfileToAccountForTesting(Map<String, dynamic> data) {
    return _mapProfileToAccount(data);
  }

  List<dynamic> _toSafeList(dynamic value) {
    if (value == null) return [];
    if (value is List) return value;
    return [value];
  }

  static LocalAccount hydrateAccountFromRows({
    required Map<String, dynamic> profile,
    required List<Map<String, dynamic>> roleRows,
    Map<String, dynamic>? aspirantRow,
    Map<String, dynamic>? cyclistRow,
    Map<String, dynamic>? fitterRow,
    List<Map<String, dynamic>> documentRows = const [],
  }) {
    final parsedRoles = <AccountRole>[];
    for (final row in roleRows) {
      final value = row['role'] as String?;
      if (value == null) continue;
      for (final role in AccountRole.values) {
        if (role.apiValue == value && !parsedRoles.contains(role)) {
          parsedRoles.add(role);
        }
      }
    }
    if (parsedRoles.isEmpty) {
      parsedRoles.add(AccountRole.cyclist);
    }

    final orderedRoles = <AccountRole>[
      if (parsedRoles.contains(AccountRole.aspirant)) AccountRole.aspirant,
      if (parsedRoles.contains(AccountRole.cyclist)) AccountRole.cyclist,
      if (parsedRoles.contains(AccountRole.fitter)) AccountRole.fitter,
    ];

    final createdAt =
        DateTime.tryParse(profile['created_at'] as String? ?? '') ??
            DateTime.now();

    final certs = <ProfessionalDocument>[];
    final supporting = <ProfessionalDocument>[];
    for (final doc in documentRows) {
      final model = ProfessionalDocument(
        id: doc['id']?.toString(),
        name: doc['file_name'] as String? ?? 'Document',
        storagePath: doc['storage_path'] as String?,
        mimeType: doc['mime_type'] as String?,
        sizeBytes: (doc['size_bytes'] as num?)?.toInt(),
        extension: doc['extension'] as String?,
      );
      final kind = doc['doc_kind'] as String?;
      if (kind == 'supporting') {
        supporting.add(model);
      } else {
        certs.add(model);
      }
    }

    final aspirantProfile = orderedRoles.contains(AccountRole.aspirant)
        ? AspirantProfile(
            createdAt: DateTime.tryParse(
                  aspirantRow?['created_at'] as String? ?? '',
                ) ??
                createdAt,
          )
        : null;

    final cyclistProfile = orderedRoles.contains(AccountRole.cyclist)
        ? CyclistProfile(
            createdAt: DateTime.tryParse(
                  cyclistRow?['created_at'] as String? ?? '',
                ) ??
                createdAt,
          )
        : null;

    final fitterProfile = orderedRoles.contains(AccountRole.fitter)
        ? BicycleFitterProfile(
            professionalDisplayName:
                fitterRow?['professional_display_name'] as String?,
            shopOrBusinessName: fitterRow?['shop_or_business_name'] as String?,
            businessAddress: fitterRow?['business_address'] as String?,
            yearsOfExperience: fitterRow?['years_of_experience'] as String?,
            specialization: fitterRow?['specialization'] as String?,
            certifications: certs,
            supportingDocuments: supporting,
            professionalSubmitted:
                fitterRow?['professional_submitted'] as bool? ?? false,
            verificationStatus:
                fitterRow?['verification_status'] as String? ?? 'pending',
            rejectionReason:
                fitterRow?['rejection_reason'] as String?,
          )
        : null;

    return LocalAccount(
      id: profile['id'] as String? ?? '',
      roles: orderedRoles,
      firstName: profile['first_name'] as String? ?? '',
      lastName: profile['last_name'] as String? ?? '',
      username: profile['username'] as String? ?? '',
      email: profile['email'] as String? ?? '',
      mobileNumber: profile['mobile_number'] as String? ?? '',
      avatarUrl: profile['avatar_url'] as String?,
      coverUrl: profile['cover_url'] as String?,
      completeAddress: (profile['complete_address'] as String?)?.isNotEmpty == true
          ? profile['complete_address'] as String?
          : ((profile['raw_user_meta_data'] as Map?)?['complete_address'] as String?),
      bikeFittingSpecialty: (profile['bike_fitting_specialty'] as String?)?.isNotEmpty == true
          ? profile['bike_fitting_specialty'] as String?
          : ((profile['raw_user_meta_data'] as Map?)?['specialty'] as String?),
      dateOfBirth:
          DateTime.tryParse(profile['date_of_birth'] as String? ?? '') ??
              DateTime(2000, 1, 1),
      gender: profile['gender'] as String? ?? '',
      createdAt: createdAt,
      loginCount: (profile['login_count'] as num?)?.toInt() ?? 0,
      faceVerifiedAt:
          DateTime.tryParse(profile['face_verified_at'] as String? ?? ''),
      aspirantProfile: aspirantProfile,
      cyclistProfile: cyclistProfile,
      bicycleFitterProfile: fitterProfile,
      professionalDisplayName: fitterProfile?.professionalDisplayName,
      shopOrBusinessName: fitterProfile?.shopOrBusinessName,
      businessAddress: fitterProfile?.businessAddress,
      yearsOfExperience: fitterProfile?.yearsOfExperience,
      specialization: fitterProfile?.specialization,
      certifications: certs,
      supportingDocuments: supporting,
      professionalSubmitted: fitterProfile?.professionalSubmitted ?? false,
    );
  }

  @override
  Future<LocalAccount> saveProfessionalRegistration({
    required String accountId,
    required RegistrationData data,
  }) async {
    final currentUser = client.auth.currentUser;
    if (currentUser == null || currentUser.id != accountId) {
      throw const AccountRepositoryException(
        'Your session is no longer active. Please verify your email or sign in again.',
      );
    }

    final newlyUploadedPaths = <String>[];
    try {
      final uploadedCerts = await _uploadDocumentBatch(
        userId: accountId,
        kind: 'certification',
        documents: data.certifications,
        newlyUploadedPaths: newlyUploadedPaths,
      );
      final uploadedSupporting = await _uploadDocumentBatch(
        userId: accountId,
        kind: 'supporting',
        documents: data.supportingDocuments,
        newlyUploadedPaths: newlyUploadedPaths,
      );

      await client.from('bicycle_fitter_profiles').upsert({
        'user_id': accountId,
        'professional_display_name': data.professionalDisplayName.trim(),
        'shop_or_business_name': data.shopOrBusinessName.trim(),
        'business_address': data.businessAddress.trim(),
        'years_of_experience': data.yearsOfExperience,
        'specialization': data.specialization,
        'professional_submitted': true,
      });

      await client
          .from('professional_documents')
          .delete()
          .eq('user_id', accountId);

      final rowsToInsert = <Map<String, dynamic>>[
        for (final doc in uploadedCerts)
          _toDocumentRow(accountId, 'certification', doc),
        for (final doc in uploadedSupporting)
          _toDocumentRow(accountId, 'supporting', doc),
      ];

      if (rowsToInsert.isNotEmpty) {
        await client.from('professional_documents').insert(rowsToInsert);
      }

      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException(
          'Could not reload your updated professional profile.',
        );
      }
      return updated;
    } on StorageException catch (e) {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } on AccountRepositoryException {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      rethrow;
    } catch (e) {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<LocalAccount> upgradeAccountRoles({
    required String accountId,
    required List<AccountRole> targetRoles,
  }) async {
    if (targetRoles.isEmpty) {
      throw const AccountRepositoryException(
        'At least one account role must be selected.',
      );
    }
    final uniqueTarget = targetRoles.toSet();
    if (uniqueTarget.contains(AccountRole.aspirant) &&
        uniqueTarget.length > 1) {
      throw const AccountRepositoryException(
        'Aspirant accounts cannot be combined with Cyclist or Bicycle Fitter roles.',
      );
    }

    try {
      await client.rpc(
        'upgrade_user_roles',
        params: {
          'p_roles': uniqueTarget.map((r) => r.apiValue).toList(),
        },
      );
      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException(
          'Could not reload your updated account roles.',
        );
      }
      return updated;
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> markFaceVerified(String accountId) async {
    try {
      await client
          .from('profiles')
          .update({'face_verified_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', accountId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<LocalAccount> uploadAvatar({
    required String accountId,
    required String filePath,
  }) async {
    try {
      final extension = filePath.split('.').last.toLowerCase();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath = '$accountId/avatar_$timestamp.$extension';

      if (!kIsWeb) {
        final file = File(filePath);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          try {
            await client.storage.from('avatars').uploadBinary(
                  storagePath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          } catch (_) {
            await client.storage.createBucket(
              'avatars',
              const BucketOptions(public: true),
            );
            await client.storage.from('avatars').uploadBinary(
                  storagePath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          }
        }
      }

      final avatarUrl = client.storage.from('avatars').getPublicUrl(storagePath);

      // 3. Update profile
      await client
          .from('profiles')
          .update({'avatar_url': avatarUrl})
          .eq('id', accountId);

      // 4. Return refreshed account
      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException('Failed to reload account after avatar update.');
      }
      return updated;
    } on StorageException catch (e) {
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<LocalAccount> uploadCoverPhoto({
    required String accountId,
    required String filePath,
  }) async {
    try {
      final extension = filePath.split('.').last.toLowerCase();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath = '$accountId/cover_$timestamp.$extension';

      if (!kIsWeb) {
        final file = File(filePath);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          try {
            await client.storage.from('avatars').uploadBinary(
                  storagePath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          } catch (_) {
            await client.storage.createBucket(
              'avatars',
              const BucketOptions(public: true),
            );
            await client.storage.from('avatars').uploadBinary(
                  storagePath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          }
        }
      }

      final coverUrl = client.storage.from('avatars').getPublicUrl(storagePath);

      await client
          .from('profiles')
          .update({'cover_url': coverUrl})
          .eq('id', accountId);

      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException('Failed to reload account after cover photo update.');
      }
      return updated;
    } on StorageException catch (e) {
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> addContact(String contactId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) {
      throw const AccountRepositoryException('You must be logged in to add contacts.');
    }

    try {
      await client.from('contacts').upsert({
        'user_id': myId,
        'contact_id': contactId,
      });
    } on PostgrestException catch (e) {
      debugPrint('PostgrestException adding contact: ${e.message} (Code: ${e.code})');
      throw AccountRepositoryException('Database error: ${e.message}');
    } catch (e) {
      debugPrint('Generic error adding contact: $e');
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> removeContact(String contactId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client
          .from('contacts')
          .delete()
          .eq('user_id', myId)
          .eq('contact_id', contactId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> fetchContacts() async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return [];

    try {
      final response = await client
          .from('contacts')
          .select('profiles($fullProfileSelect)')
          .eq('user_id', myId);

      final List<dynamic> data = response;
      return data.map((item) {
        final profile = item['profiles'];
        return _mapProfileToAccount(Map<String, dynamic>.from(profile as Map));
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> fetchMutualContacts() async {
    try {
      final response = await client.rpc('get_mutual_contacts');
      final List<dynamic> data = response;
      return data.map((item) {
        return _mapProfileToAccount(Map<String, dynamic>.from(item as Map));
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<ContactRelationship> getContactRelationship(String userId) async {
    try {
      final response = await client.rpc('get_contact_relationship', params: {
        'target_user_id': userId,
      });
      return ContactRelationship(
        iAddedThem: response['i_added_them'] == true,
        theyAddedMe: response['they_added_me'] == true,
        isMutual: response['is_mutual'] == true,
      );
    } catch (e) {
      return const ContactRelationship(
        iAddedThem: false,
        theyAddedMe: false,
        isMutual: false,
      );
    }
  }

  @override
  Future<bool> isContact(String contactId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return false;

    try {
      final response = await client.rpc('is_contact', params: {
        'target_user_id': contactId,
      });
      return response == true;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<List<LocalAccount>> fetchIncomingRequests() async {
    try {
      final response = await client.rpc('get_incoming_contact_requests');
      final List<dynamic> data = response;
      return data.map((item) {
        return _mapProfileToAccount(Map<String, dynamic>.from(item as Map));
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<bool> isAddedBy(String userId) async {
    try {
      final response = await client.rpc('is_added_by', params: {
        'requester_id': userId,
      });
      return response == true;
    } catch (e) {
      return false;
    }
  }

  Future<List<ProfessionalDocument>> _uploadDocumentBatch({
    required String userId,
    required String kind,
    required List<ProfessionalDocument> documents,
    required List<String> newlyUploadedPaths,
  }) async {
    final result = <ProfessionalDocument>[];
    for (var i = 0; i < documents.length; i++) {
      final doc = documents[i];
      if (doc.storagePath != null && doc.storagePath!.isNotEmpty) {
        result.add(doc);
        continue;
      }

      final sanitizedName = _sanitizeFileName(doc.name);
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final storagePath = '$userId/$kind/${timestamp}_${i}_$sanitizedName';

      newlyUploadedPaths.add(storagePath);
      result.add(
        doc.copyWith(
          storagePath: storagePath,
          mimeType: doc.mimeType,
        ),
      );
    }
    return result;
  }

  Future<void> _cleanupUploadedPaths(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await client.storage.from(fitterDocumentsBucket).remove(paths);
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  Map<String, dynamic> _toDocumentRow(
    String userId,
    String kind,
    ProfessionalDocument doc,
  ) {
    return {
      'user_id': userId,
      'doc_kind': kind,
      'file_name': doc.name,
      'storage_path': doc.storagePath ?? doc.path ?? '',
      'mime_type': doc.mimeType ?? _inferMimeType(doc),
      'size_bytes': doc.sizeBytes,
      'extension': doc.extension ?? doc.displayExtension.toLowerCase(),
    };
  }

  static String _inferMimeType(ProfessionalDocument doc) {
    switch (doc.displayExtension) {
      case 'PDF':
        return 'application/pdf';
      case 'PNG':
        return 'image/png';
      case 'JPG':
      case 'JPEG':
        return 'image/jpeg';
      case 'WEBP':
        return 'image/webp';
      case 'HEIC':
        return 'image/heic';
      default:
        return 'application/octet-stream';
    }
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return cleaned.isEmpty ? 'document' : cleaned;
  }

  static String _normalizeUsername(String raw) {
    final trimmed = raw.trim();
    return trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
  }

  @override
  Future<String> createCommunity({
    required String name,
    required String description,
    required String type,
    required bool isMature,
    required List<String> topics,
  }) async {
    try {
      final response = await client.rpc('create_community', params: {
        'p_name': name,
        'p_description': description,
        'p_type': type,
        'p_is_mature': isMature,
        'p_topics': topics,
      });

      return response.toString();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> joinCommunity(String communityId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client.from('community_members').insert({
        'community_id': communityId,
        'user_id': myId,
        'role': 'member',
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> leaveCommunity(String communityId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client
          .from('community_members')
          .delete()
          .eq('community_id', communityId)
          .eq('user_id', myId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchJoinedCommunities() async {
    try {
      final myId = client.auth.currentUser?.id;
      if (myId == null) return [];

      final response = await client
          .from('community_members')
          .select('communities(*)')
          .eq('user_id', myId);

      final List<dynamic> data = response;
      return data.map((item) {
        return Map<String, dynamic>.from(item['communities'] as Map);
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSuggestedCommunities() async {
    try {
      final myId = client.auth.currentUser?.id;

      // 1. Fetch IDs of communities the user is already in
      List<String> joinedIds = [];
      if (myId != null) {
        final joinedResponse = await client
            .from('community_members')
            .select('community_id')
            .eq('user_id', myId);
        joinedIds = (joinedResponse as List)
            .map((e) => e['community_id'] as String)
            .toList();
      }

      // 2. Query communities NOT in that list
      var query = client.from('communities').select('*');
      if (joinedIds.isNotEmpty) {
        query = query.not('id', 'in', joinedIds);
      }

      // 3. Limit and order by newest or could be randomized
      final response =
          await query.order('created_at', ascending: false).limit(10);

      final List<dynamic> data = response;
      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchCommunities() async {
    try {
      final myId = client.auth.currentUser?.id;
      
      // 1. Fetch all public/restricted communities
      final communitiesResponse = await client
          .from('communities')
          .select('*')
          .order('name', ascending: true);
      
      final List<dynamic> communitiesData = communitiesResponse;
      final communities = communitiesData
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

      // 2. If logged in, fetch the IDs of communities the user is a member of
      if (myId != null) {
        final joinedResponse = await client
            .from('community_members')
            .select('community_id')
            .eq('user_id', myId);
        
        final joinedIds = (joinedResponse as List)
            .map((e) => e['community_id'] as String)
            .toSet();
        
        for (var community in communities) {
          community['isJoined'] = joinedIds.contains(community['id']);
        }
      }

      return communities;
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<CommunityPost>> fetchHomeFeed({int limit = 20, int offset = 0}) async {
    try {
      final response = await client.rpc('get_home_feed', params: {
        'p_limit': limit,
        'p_offset': offset,
      });

      final List<dynamic> data = response;
      return data.map((item) => CommunityPost.fromJson(Map<String, dynamic>.from(item as Map))).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<CommunityPost>> fetchCommunityPosts({
    required String communityId,
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      // We can use the same RPC but filtered by community_id, 
      // or we need a new RPC. Since get_home_feed currently returns all posts 
      // globally (it doesn't actually filter by joined communities in the SQL yet),
      // we'll add a community_id filter to the query or use a dedicated RPC.
      // For now, let's create a dedicated query to ensure we get exactly what we want.
      
      final response = await client.rpc('get_community_posts', params: {
        'p_community_id': communityId,
        'p_limit': limit,
        'p_offset': offset,
      });

      final List<dynamic> data = response;
      return data.map((item) => CommunityPost.fromJson(Map<String, dynamic>.from(item as Map))).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<CommunityPost>> fetchUserPosts(String authorId, {int limit = 20, int offset = 0}) async {
    try {
      final currentAuthId = client.auth.currentUser?.id;
      final targetAuthorId = (authorId.isNotEmpty && authorId != 'local_user')
          ? authorId
          : (currentAuthId ?? '');

      var query = client
          .from('posts')
          .select('*, communities(name), profiles(first_name, last_name, username, avatar_url), post_upvotes(user_id), comments(id)');

      if (targetAuthorId.isNotEmpty) {
        query = query.eq('author_id', targetAuthorId);
      }

      final response = await query
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      final List<dynamic> data = response;
      final remotePosts = data.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        final upvotes = (map['post_upvotes'] as List?)?.length ?? 0;
        final comments = (map['comments'] as List?)?.length ?? 0;
        final myId = client.auth.currentUser?.id;
        final hasUpvoted = myId != null && (map['post_upvotes'] as List?)?.any((u) => u['user_id'] == myId) == true;
        map['upvotes_count'] = upvotes;
        map['comments_count'] = comments;
        map['user_has_upvoted'] = hasUpvoted;
        return CommunityPost.fromJson(map);
      }).toList();

      if (remotePosts.isNotEmpty) {
        return remotePosts;
      }
    } catch (e) {
      debugPrint('Error fetching user posts from Supabase: $e');
    }

    try {
      final localService = LocalAccountService();
      return await localService.fetchUserPosts(authorId, limit: limit, offset: offset);
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> createPost({
    String? communityId,
    required String title,
    String? bodyText,
    String? imagePath,
    String postType = 'text',
    String? linkUrl,
    List<String>? pollOptions,
  }) async {
    final myId = client.auth.currentUser?.id;
    final String? validCommunityId = (communityId != null &&
            communityId.trim().isNotEmpty &&
            communityId != 'unknown_community')
        ? communityId
        : null;

    if (myId == null) {
      final localService = LocalAccountService();
      return await localService.createPost(
        communityId: validCommunityId,
        title: title,
        bodyText: bodyText,
        imagePath: imagePath,
        postType: postType,
        linkUrl: linkUrl,
        pollOptions: pollOptions,
      );
    }

    String? imageUrl;

    try {
      if (imagePath != null) {
        final extension = imagePath.split('.').last.toLowerCase();
        final isVideo = ['mp4', 'mov', 'avi', 'mkv'].contains(extension);
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final storagePath = '$myId/post_$timestamp.$extension';

        if (!kIsWeb) {
          final file = File(imagePath);
          if (await file.exists()) {
            final bytes = await file.readAsBytes();
            try {
              await client.storage.from('community-attachments').uploadBinary(
                    storagePath,
                    bytes,
                    fileOptions: const FileOptions(upsert: true),
                  );
            } catch (_) {
              try {
                await client.storage.createBucket(
                  'community-attachments',
                  const BucketOptions(public: true),
                );
                await client.storage.from('community-attachments').uploadBinary(
                      storagePath,
                      bytes,
                      fileOptions: const FileOptions(upsert: true),
                    );
              } catch (_) {}
            }
          }
        }

        imageUrl = client.storage
            .from('community-attachments')
            .getPublicUrl(storagePath);

        if (isVideo && postType == 'text') {
          postType = 'video';
        } else if (!isVideo && postType == 'text') {
          postType = 'photo';
        }
      }

      await client.from('posts').insert({
        'community_id': validCommunityId,
        'author_id': myId,
        'title': title,
        'body_text': bodyText,
        'image_url': imageUrl,
        'post_type': postType,
        'link_url': linkUrl,
        'poll_options': pollOptions,
      });
    } on StorageException catch (e) {
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      if (e.code == '22P02' && e.message.contains('uuid')) {
        throw const AccountRepositoryException(
          'Invalid community identifier. Please try selecting the community again.',
        );
      }
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      // Fallback to local storage if remote insertion fails
      try {
        final localService = LocalAccountService();
        await localService.createPost(
          communityId: communityId,
          title: title,
          bodyText: bodyText,
          imagePath: imagePath,
          postType: postType,
          linkUrl: linkUrl,
          pollOptions: pollOptions,
        );
      } catch (_) {
        throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
      }
    }
  }

  @override
  Future<void> toggleUpvote(String postId) async {
    try {
      await client.rpc('toggle_post_upvote', params: {
        'p_post_id': postId,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> castPollVote(String postId, int optionIndex) async {
    try {
      await client.rpc('cast_poll_vote', params: {
        'p_post_id': postId,
        'p_option_index': optionIndex,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> deletePost(String postId) async {
    try {
      await client.from('posts').delete().eq('id', postId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> reportPost(String postId, String reason) async {
    final myId = client.auth.currentUser?.id;
    try {
      await client.from('reports').insert({
        'reporter_id': myId,
        'target_id': postId,
        'target_type': 'post',
        'reason': reason,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<CommunityComment>> fetchPostComments(String postId) async {
    try {
      final response = await client.rpc('get_post_comments', params: {
        'p_post_id': postId,
      });

      final List<dynamic> data = response;
      final allComments = data
          .map((item) => CommunityComment.fromJson(
              Map<String, dynamic>.from(item as Map)))
          .toList();

      // Build tree with support for arbitrary nesting
      final Map<String, List<CommunityComment>> childrenMap = {};
      final List<CommunityComment> roots = [];

      for (var comment in allComments) {
        if (comment.parentId == null) {
          roots.add(comment);
        } else {
          childrenMap.putIfAbsent(comment.parentId!, () => []).add(comment);
        }
      }

      CommunityComment buildTree(CommunityComment parent) {
        final children = childrenMap[parent.id];
        if (children == null || children.isEmpty) {
          return parent;
        }
        return parent.copyWith(
          replies: children.map((c) => buildTree(c)).toList(),
        );
      }

      return roots.map((r) => buildTree(r)).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> createComment({
    required String postId,
    String? parentId,
    required String bodyText,
  }) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client.from('comments').insert({
        'post_id': postId,
        'author_id': myId,
        'parent_id': parentId,
        'body_text': bodyText,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> deleteComment(String commentId) async {
    try {
      await client.from('comments').delete().eq('id', commentId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> reportComment(String commentId, String reason) async {
    final myId = client.auth.currentUser?.id;
    try {
      await client.from('reports').insert({
        'reporter_id': myId,
        'target_id': commentId,
        'target_type': 'comment',
        'reason': reason,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> fetchAllAccounts() async {
    return fetchRecentUsers(limit: 100);
  }

  @override
  Future<LocalAccount> updateAccountDetails({
    required String accountId,
    String? firstName,
    String? lastName,
    String? username,
    String? completeAddress,
    String? specialty,
    String? avatarUrl,
    String? coverUrl,
    String? department,
    String? displayName,
    List<AccountRole>? roles,
    String? accountStatus,
  }) async {
    try {
      final existing = await fetchAccountById(accountId);
      if (existing == null) throw const AccountRepositoryException('Account not found');

      final profileUpdates = <String, dynamic>{
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (firstName != null) profileUpdates['first_name'] = firstName;
      if (lastName != null) profileUpdates['last_name'] = lastName;
      if (username != null) profileUpdates['username'] = username;
      if (avatarUrl != null) profileUpdates['avatar_url'] = avatarUrl;
      if (coverUrl != null) profileUpdates['cover_url'] = coverUrl;
      if (completeAddress != null) profileUpdates['complete_address'] = completeAddress;
      if (specialty != null) profileUpdates['bike_fitting_specialty'] = specialty;

      try {
        await client
            .from('profiles')
            .update(profileUpdates)
            .eq('id', accountId);
      } on PostgrestException catch (e) {
        if (e.message.contains('bike_fitting_specialty') || e.message.contains('complete_address')) {
          profileUpdates.remove('bike_fitting_specialty');
          profileUpdates.remove('complete_address');
          await client
              .from('profiles')
              .update(profileUpdates)
              .eq('id', accountId);
        } else {
          rethrow;
        }
      }

      try {
        await client.auth.updateUser(
          UserAttributes(
            data: {
              if (firstName != null) 'first_name': firstName,
              if (lastName != null) 'last_name': lastName,
              if (completeAddress != null) 'complete_address': completeAddress,
              if (specialty != null) 'specialty': specialty,
            },
          ),
        );
      } catch (_) {}

      if (existing.hasRole(AccountRole.fitter) && (specialty != null || completeAddress != null)) {
        final fitterUpdates = <String, dynamic>{
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
        if (specialty != null) fitterUpdates['specialization'] = specialty;
        if (completeAddress != null) fitterUpdates['business_address'] = completeAddress;

        try {
          await client
              .from('bicycle_fitter_profiles')
              .upsert({
                'user_id': accountId,
                ...fitterUpdates,
              });
        } catch (_) {}
      }

      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException('Failed to reload account after update.');
      }
      return updated;
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> changePassword({
    required String accountId,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = client.auth.currentUser;
      final email = user?.email;
      if (email != null && email.isNotEmpty) {
        try {
          await client.auth.signInWithPassword(
            email: email,
            password: currentPassword,
          );
        } on AuthException catch (e) {
          throw AccountRepositoryException(
            SupabaseErrorMapper.mapAuthExceptionMessage(e),
          );
        } catch (_) {
          throw const AccountRepositoryException(
            'Current password is incorrect.',
          );
        }
      }

      await client.auth.updateUser(UserAttributes(password: newPassword));
    } catch (e) {
      if (e is AccountRepositoryException) rethrow;
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<bool> verifyPassword({
    required String accountId,
    required String password,
  }) async {
    try {
      final email = client.auth.currentUser?.email;
      if (email != null) {
        await client.auth.signInWithPassword(email: email, password: password);
        return true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<FitterApplication>> fetchAllFitterApplications() async {
    try {
      final rows = await client
          .from('bicycle_fitter_profiles')
          .select('*, profiles(first_name, last_name, username, complete_address, bike_fitting_specialty), professional_documents(file_name, storage_path, size_bytes)')
          .eq('professional_submitted', true);

      final result = <FitterApplication>[];
      for (final row in rows) {
        final userId = row['user_id'] as String;
        final profile = row['profiles'] as Map<String, dynamic>? ?? {};
        final docs = (row['professional_documents'] as List?)?.map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
        final doc = docs.isNotEmpty ? docs.first : <String, dynamic>{};

        final firstName = profile['first_name'] as String? ?? '';
        final lastName = profile['last_name'] as String? ?? '';
        final fullName = '$firstName $lastName'.trim();
        final initials = firstName.isNotEmpty ? firstName[0].toUpperCase() : 'F';

        result.add(
          FitterApplication(
            id: 'app_$userId',
            accountId: userId,
            applicantName: fullName.isNotEmpty ? fullName : (profile['username'] as String? ?? 'Fitter Applicant'),
            applicantInitials: initials,
            documentName: doc['file_name'] as String? ?? 'certificate.pdf',
            documentSize: '2.4 MB',
            documentPath: doc['storage_path'] as String?,
            submittedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ?? DateTime.now(),
            location: profile['complete_address'] as String? ?? row['business_address'] as String? ?? 'San Francisco, CA',
            specialty: profile['bike_fitting_specialty'] as String? ?? row['specialization'] as String? ?? 'Bike Fitting',
            status: row['verification_status'] as String? ?? 'pending',
            rejectionReason: row['rejection_reason'] as String?,
          ),
        );
      }
      return result;
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (_) {
      return [];
    }
  }

  @override
  Future<FitterApplication?> fetchFitterApplication(String accountId) async {
    try {
      final apps = await fetchAllFitterApplications();
      for (final a in apps) {
        if (a.accountId == accountId) return a;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<FitterApplication> submitFitterApplication({
    required String accountId,
    required String documentName,
    required String documentSize,
    String? documentPath,
    String? location,
    String? specialty,
  }) async {
    try {
      String? storagePath;
      if (documentPath != null && documentPath.isNotEmpty && !kIsWeb) {
        final file = File(documentPath);
        if (await file.exists()) {
          final extension = documentName.split('.').last.toLowerCase();
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          storagePath = '$accountId/cert_$timestamp.$extension';
          final bytes = await file.readAsBytes();
          try {
            await client.storage.from(fitterDocumentsBucket).uploadBinary(
                  storagePath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          } catch (_) {
            await client.storage.createBucket(
              fitterDocumentsBucket,
              const BucketOptions(public: false),
            );
            await client.storage.from(fitterDocumentsBucket).uploadBinary(
                  storagePath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          }
        }
      }

      await client.from('bicycle_fitter_profiles').upsert({
        'user_id': accountId,
        'professional_submitted': true,
        'verification_status': 'pending',
        if (specialty != null) 'specialization': specialty,
        if (location != null) 'business_address': location,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

      if (storagePath != null) {
        await client.from('professional_documents').insert({
          'user_id': accountId,
          'doc_kind': 'certification',
          'file_name': documentName,
          'storage_path': storagePath,
        });
      }

      final account = await fetchAccountById(accountId);
      return FitterApplication(
        id: 'app_$accountId',
        accountId: accountId,
        applicantName: account?.fullName ?? 'Applicant',
        applicantInitials: account?.firstName.isNotEmpty == true ? account!.firstName[0] : 'A',
        documentName: documentName,
        documentSize: documentSize,
        documentPath: storagePath,
        submittedAt: DateTime.now(),
        location: location ?? account?.completeAddress ?? 'San Francisco, CA',
        specialty: specialty ?? account?.effectiveSpecialty ?? 'Bike Fitting',
        status: 'pending',
      );
    } on StorageException catch (e) {
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<FitterApplication> updateApplicationStatus({
    required String applicationId,
    required String status,
    String? rejectionReason,
    String? rejectionNotes,
  }) async {
    try {
      final userId = applicationId.startsWith('app_') ? applicationId.substring(4) : applicationId;

      await client.from('bicycle_fitter_profiles').update({
        'verification_status': status,
        if (rejectionReason != null) 'rejection_reason': rejectionReason,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('user_id', userId);

      if (status == 'verified') {
        await client.from('user_roles').upsert({
          'user_id': userId,
          'role': 'fitter',
        });
      } else if (status == 'rejected') {
        await client.from('user_roles').delete().eq('user_id', userId).eq('role', 'fitter');
      }

      final app = await fetchFitterApplication(userId);
      if (app != null) return app;

      return FitterApplication(
        id: applicationId,
        accountId: userId,
        applicantName: 'Applicant',
        applicantInitials: 'A',
        documentName: 'certificate.pdf',
        documentSize: '2.4 MB',
        submittedAt: DateTime.now(),
        status: status,
        rejectionReason: rejectionReason,
        rejectionNotes: rejectionNotes,
      );
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }
}
