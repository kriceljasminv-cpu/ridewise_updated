import 'registration_data.dart';

class FitterApplication {
  final String id;
  final String accountId;
  final String applicantName;
  final String applicantInitials;
  final AccountRole appliedRole;
  final String documentName;
  final String documentSize;
  final String? documentPath;
  final DateTime submittedAt;
  final String location;
  final String specialty;
  final String status; // 'pending', 'verified', 'rejected'
  final String? rejectionReason;
  final String? rejectionNotes;

  const FitterApplication({
    required this.id,
    required this.accountId,
    required this.applicantName,
    required this.applicantInitials,
    this.appliedRole = AccountRole.fitter,
    required this.documentName,
    required this.documentSize,
    this.documentPath,
    required this.submittedAt,
    this.location = 'San Francisco, CA',
    this.specialty = 'Road & Triathlon',
    this.status = 'pending',
    this.rejectionReason,
    this.rejectionNotes,
  });

  bool get isPending => status == 'pending';
  bool get isVerified => status == 'verified';
  bool get isRejected => status == 'rejected';

  FitterApplication copyWith({
    String? id,
    String? accountId,
    String? applicantName,
    String? applicantInitials,
    AccountRole? appliedRole,
    String? documentName,
    String? documentSize,
    String? documentPath,
    DateTime? submittedAt,
    String? location,
    String? specialty,
    String? status,
    String? rejectionReason,
    String? rejectionNotes,
  }) {
    return FitterApplication(
      id: id ?? this.id,
      accountId: accountId ?? this.accountId,
      applicantName: applicantName ?? this.applicantName,
      applicantInitials: applicantInitials ?? this.applicantInitials,
      appliedRole: appliedRole ?? this.appliedRole,
      documentName: documentName ?? this.documentName,
      documentSize: documentSize ?? this.documentSize,
      documentPath: documentPath ?? this.documentPath,
      submittedAt: submittedAt ?? this.submittedAt,
      location: location ?? this.location,
      specialty: specialty ?? this.specialty,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      rejectionNotes: rejectionNotes ?? this.rejectionNotes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'accountId': accountId,
      'applicantName': applicantName,
      'applicantInitials': applicantInitials,
      'appliedRole': appliedRole.apiValue,
      'documentName': documentName,
      'documentSize': documentSize,
      'documentPath': documentPath,
      'submittedAt': submittedAt.toIso8601String(),
      'location': location,
      'specialty': specialty,
      'status': status,
      'rejectionReason': rejectionReason,
      'rejectionNotes': rejectionNotes,
    };
  }

  factory FitterApplication.fromJson(Map<String, dynamic> json) {
    final roleStr = json['appliedRole'] as String? ?? 'fitter';
    final role = AccountRole.values.firstWhere(
      (r) => r.apiValue == roleStr,
      orElse: () => AccountRole.fitter,
    );

    return FitterApplication(
      id: json['id'] as String? ?? '',
      accountId: json['accountId'] as String? ?? '',
      applicantName: json['applicantName'] as String? ?? 'Applicant',
      applicantInitials: json['applicantInitials'] as String? ?? 'AP',
      appliedRole: role,
      documentName: json['documentName'] as String? ?? 'document.pdf',
      documentSize: json['documentSize'] as String? ?? '1.0 MB',
      documentPath: json['documentPath'] as String?,
      submittedAt: DateTime.tryParse(json['submittedAt'] as String? ?? '') ??
          DateTime.now(),
      location: json['location'] as String? ?? 'San Francisco, CA',
      specialty: json['specialty'] as String? ?? 'Road & Triathlon',
      status: json['status'] as String? ?? 'pending',
      rejectionReason: json['rejectionReason'] as String?,
      rejectionNotes: json['rejectionNotes'] as String?,
    );
  }
}
