class CreatorProfile {
  final String uid;
  final String name;
  final String profileImage;
  final String bio;
  final String location;
  final String state;
  final List<String> socialLinks;
  final List<String> portfolio;
  final List<String> exhibitionPictures;
  final String story;
  /// 'Unverified', 'In-Process', 'Verified' or 'Rejected'.
  final String verificationStatus;

  /// Admin's reason when verification was rejected.
  final String verificationNote;
  final String businessName;

  // Legacy: older profiles stored verification documents publicly. New
  // submissions keep them in the private `creator_verifications` collection.
  final String address;
  final String latestPhoto;
  final String idCard;

  CreatorProfile({
    required this.uid,
    required this.name,
    required this.profileImage,
    required this.bio,
    required this.location,
    this.state = '',
    required this.socialLinks,
    required this.portfolio,
    this.exhibitionPictures = const [],
    required this.story,
    this.verificationStatus = 'Unverified',
    this.verificationNote = '',
    this.businessName = '',
    this.address = '',
    this.latestPhoto = '',
    this.idCard = '',
  });

  /// What shoppers see as this creator's name: the store name when one is
  /// set, otherwise the creator's own name. Use this wherever the creator's
  /// name is shown so both sides always agree.
  String get displayName => businessName.trim().isNotEmpty
      ? businessName.trim()
      : name.trim().isNotEmpty
      ? name.trim()
      : 'MadeByHands creator';

  bool get isVerified => verificationStatus == 'Verified';
  bool get isUnderReview => verificationStatus == 'In-Process';
  bool get isVerificationRejected => verificationStatus == 'Rejected';
}
