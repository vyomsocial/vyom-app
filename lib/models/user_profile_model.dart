/// Extended user profile — public-facing fields plus private DOB.
/// IMPORTANT: dateOfBirthPrivate must NEVER be included in public DTOs.
class UserProfile {
  final String userId;
  final String? displayName;

  /// Private — never expose raw. Use [age] getter instead.
  final DateTime? dateOfBirthPrivate;

  final String? gender;
  final String? pronouns;
  final String? headline;
  final String? bio;
  final String? shortBio;
  final String? personalIntro;
  final String? aboutMe;
  final String? thingsIEnjoy;
  final String? personalStrengths;
  final String? whatMakesHappy;
  final String? idealWeekend;
  final String? whatPeopleKnow;
  final String? city;
  final String? state;
  final String? country;
  final String? hometown;
  final List<String> languages;
  final String? education;
  final String? profession;
  final String? industry;
  final String? jobTitle;
  final String? workMode;
  final String? instagramId;

  /// Computed age — never exposes raw DOB.
  int? get age {
    if (dateOfBirthPrivate == null) return null;
    final now = DateTime.now();
    int computedAge = now.year - dateOfBirthPrivate!.year;
    if (now.month < dateOfBirthPrivate!.month ||
        (now.month == dateOfBirthPrivate!.month &&
            now.day < dateOfBirthPrivate!.day)) {
      computedAge--;
    }
    return computedAge;
  }

  const UserProfile({
    required this.userId,
    this.displayName,
    this.dateOfBirthPrivate,
    this.gender,
    this.pronouns,
    this.headline,
    this.bio,
    this.shortBio,
    this.personalIntro,
    this.aboutMe,
    this.thingsIEnjoy,
    this.personalStrengths,
    this.whatMakesHappy,
    this.idealWeekend,
    this.whatPeopleKnow,
    this.city,
    this.state,
    this.country,
    this.hometown,
    this.languages = const [],
    this.education,
    this.profession,
    this.industry,
    this.jobTitle,
    this.workMode,
    this.instagramId,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      userId: json['user_id'] as String,
      displayName: json['display_name'] as String?,
      dateOfBirthPrivate: json['date_of_birth_private'] != null
          ? DateTime.parse(json['date_of_birth_private'] as String)
          : null,
      gender: json['gender'] as String?,
      pronouns: json['pronouns'] as String?,
      headline: json['headline'] as String?,
      bio: json['bio'] as String?,
      shortBio: json['short_bio'] as String?,
      personalIntro: json['personal_intro'] as String?,
      aboutMe: json['about_me'] as String?,
      thingsIEnjoy: json['things_i_enjoy'] as String?,
      personalStrengths: json['personal_strengths'] as String?,
      whatMakesHappy: json['what_makes_happy'] as String?,
      idealWeekend: json['ideal_weekend'] as String?,
      whatPeopleKnow: json['what_people_know'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      country: json['country'] as String?,
      hometown: json['hometown'] as String?,
      languages:
          (json['languages'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      education: json['education'] as String?,
      profession: json['profession'] as String?,
      industry: json['industry'] as String?,
      jobTitle: json['job_title'] as String?,
      workMode: json['work_mode'] as String?,
      instagramId: json['instagram_id'] as String?,
    );
  }

  /// toJson does NOT include dateOfBirthPrivate in this representation.
  /// Use toJsonPrivate() when saving to the secure backend table.
  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'display_name': displayName,
    'gender': gender,
    'pronouns': pronouns,
    'headline': headline,
    'bio': bio,
    'short_bio': shortBio,
    'personal_intro': personalIntro,
    'about_me': aboutMe,
    'things_i_enjoy': thingsIEnjoy,
    'personal_strengths': personalStrengths,
    'what_makes_happy': whatMakesHappy,
    'ideal_weekend': idealWeekend,
    'what_people_know': whatPeopleKnow,
    'city': city,
    'state': state,
    'country': country,
    'hometown': hometown,
    'languages': languages,
    'education': education,
    'profession': profession,
    'industry': industry,
    'job_title': jobTitle,
    'work_mode': workMode,
    if (instagramId != null && instagramId!.isNotEmpty)
      'instagram_id': instagramId,
  };

  /// Full serialization including DOB — only for backend persistence.
  Map<String, dynamic> toJsonPrivate() => {
    ...toJson(),
    'date_of_birth_private': dateOfBirthPrivate?.toIso8601String(),
  };

  UserProfile copyWith({
    String? userId,
    Object? displayName = _upSentinel,
    Object? dateOfBirthPrivate = _upSentinel,
    Object? gender = _upSentinel,
    Object? pronouns = _upSentinel,
    Object? headline = _upSentinel,
    Object? bio = _upSentinel,
    Object? shortBio = _upSentinel,
    Object? personalIntro = _upSentinel,
    Object? aboutMe = _upSentinel,
    Object? thingsIEnjoy = _upSentinel,
    Object? personalStrengths = _upSentinel,
    Object? whatMakesHappy = _upSentinel,
    Object? idealWeekend = _upSentinel,
    Object? whatPeopleKnow = _upSentinel,
    Object? city = _upSentinel,
    Object? state = _upSentinel,
    Object? country = _upSentinel,
    Object? hometown = _upSentinel,
    List<String>? languages,
    Object? education = _upSentinel,
    Object? profession = _upSentinel,
    Object? industry = _upSentinel,
    Object? jobTitle = _upSentinel,
    Object? workMode = _upSentinel,
    Object? instagramId = _upSentinel,
  }) {
    return UserProfile(
      userId: userId ?? this.userId,
      displayName: displayName == _upSentinel
          ? this.displayName
          : displayName as String?,
      dateOfBirthPrivate: dateOfBirthPrivate == _upSentinel
          ? this.dateOfBirthPrivate
          : dateOfBirthPrivate as DateTime?,
      gender: gender == _upSentinel ? this.gender : gender as String?,
      pronouns: pronouns == _upSentinel ? this.pronouns : pronouns as String?,
      headline: headline == _upSentinel ? this.headline : headline as String?,
      bio: bio == _upSentinel ? this.bio : bio as String?,
      shortBio: shortBio == _upSentinel ? this.shortBio : shortBio as String?,
      personalIntro: personalIntro == _upSentinel
          ? this.personalIntro
          : personalIntro as String?,
      aboutMe: aboutMe == _upSentinel ? this.aboutMe : aboutMe as String?,
      thingsIEnjoy: thingsIEnjoy == _upSentinel
          ? this.thingsIEnjoy
          : thingsIEnjoy as String?,
      personalStrengths: personalStrengths == _upSentinel
          ? this.personalStrengths
          : personalStrengths as String?,
      whatMakesHappy: whatMakesHappy == _upSentinel
          ? this.whatMakesHappy
          : whatMakesHappy as String?,
      idealWeekend: idealWeekend == _upSentinel
          ? this.idealWeekend
          : idealWeekend as String?,
      whatPeopleKnow: whatPeopleKnow == _upSentinel
          ? this.whatPeopleKnow
          : whatPeopleKnow as String?,
      city: city == _upSentinel ? this.city : city as String?,
      state: state == _upSentinel ? this.state : state as String?,
      country: country == _upSentinel ? this.country : country as String?,
      hometown: hometown == _upSentinel ? this.hometown : hometown as String?,
      languages: languages ?? this.languages,
      education: education == _upSentinel
          ? this.education
          : education as String?,
      profession: profession == _upSentinel
          ? this.profession
          : profession as String?,
      industry: industry == _upSentinel ? this.industry : industry as String?,
      jobTitle: jobTitle == _upSentinel ? this.jobTitle : jobTitle as String?,
      workMode: workMode == _upSentinel ? this.workMode : workMode as String?,
      instagramId: instagramId == _upSentinel
          ? this.instagramId
          : instagramId as String?,
    );
  }
}

const _upSentinel = Object();
