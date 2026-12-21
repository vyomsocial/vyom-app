import 'package:flutter/foundation.dart';

/// Shared ChangeNotifier that holds all onboarding form state across all 17 steps.
class OnboardingData extends ChangeNotifier {
  // ── Step completion tracking ──────────────────────────────────────────────
  final Map<int, bool> _stepComplete = {};

  bool isStepComplete(int step) => _stepComplete[step] ?? false;

  double overallCompletion() {
    if (_stepComplete.isEmpty) return 0.0;
    final completed = _stepComplete.values.where((v) => v).length;
    return completed / 17.0;
  }

  void setStepComplete(int step, bool complete) {
    _stepComplete[step] = complete;
    notifyListeners();
  }

  void setStepData(int step, Map<String, dynamic> data) {
    _stepComplete[step] = true;
    data.forEach((key, value) {
      switch (key) {
        // Step 1 — Account Setup
        case 'fullName':
          fullName = value as String?;
        case 'displayName':
          displayName = value as String?;
        case 'email':
          email = value as String?;
        case 'phone':
          phone = value as String?;
        case 'username':
          username = value as String?;
        case 'instagramId':
          instagramId = value as String?;
        // Step 2 — Age Eligibility
        case 'dateOfBirth':
          dateOfBirth = value as DateTime?;
        case 'parentGuardianEmail':
          parentGuardianEmail = value as String?;
        // Step 3 — Personal Info
        case 'gender':
          gender = value as String?;
        case 'pronouns':
          pronouns = value as String?;
        case 'city':
          city = value as String?;
        case 'state':
          state = value as String?;
        case 'country':
          country = value as String?;
        case 'hometown':
          hometown = value as String?;
        case 'languages':
          languages = List<String>.from(value as List);
        case 'education':
          education = value as String?;
        case 'profession':
          profession = value as String?;
        case 'industry':
          industry = value as String?;
        case 'jobTitle':
          jobTitle = value as String?;
        case 'workMode':
          workMode = value as String?;
        case 'headline':
          headline = value as String?;
        // Step 4 — About Me
        case 'shortBio':
          shortBio = value as String?;
        case 'personalIntro':
          personalIntro = value as String?;
        case 'aboutMe':
          aboutMe = value as String?;
        case 'thingsIEnjoy':
          thingsIEnjoy = value as String?;
        case 'personalStrengths':
          personalStrengths = value as String?;
        case 'whatMakesHappy':
          whatMakesHappy = value as String?;
        case 'idealWeekend':
          idealWeekend = value as String?;
        case 'whatPeopleKnow':
          whatPeopleKnow = value as String?;
        case 'bio':
          bio = value as String?;
        // Step 5 — Personality
        case 'energyType':
          energyType = value as String?;
        case 'calmVsEnergetic':
          calmVsEnergetic = (value as num).toDouble();
        case 'spontaneousVsPlanner':
          spontaneousVsPlanner = (value as num).toDouble();
        case 'socialVsPrivate':
          socialVsPrivate = (value as num).toDouble();
        case 'creativeVsAnalytical':
          creativeVsAnalytical = (value as num).toDouble();
        case 'emotionalVsPractical':
          emotionalVsPractical = (value as num).toDouble();
        case 'communicationStyle':
          communicationStyle = value as String?;
        case 'conflictStyle':
          conflictStyle = value as String?;
        case 'socialEnergy':
          socialEnergy = value as String?;
        case 'loveLanguages':
          loveLanguages = List<String>.from(value as List);
        case 'personalValues':
          personalValues = List<String>.from(value as List);
        // Step 6 — Interests
        case 'interests':
          interests = List<String>.from(value as List);
        case 'favouriteInterests':
          favouriteInterests = List<String>.from(value as List);
        case 'customInterests':
          customInterests = List<String>.from(value as List);
        // Step 7 — Lifestyle
        case 'routineType':
          routineType = value as String?;
        case 'fitnessFrequency':
          fitnessFrequency = value as String?;
        case 'foodPreferences':
          foodPreferences = List<String>.from(value as List);
        case 'petPreference':
          petPreference = value as String?;
        case 'travelFrequency':
          travelFrequency = value as String?;
        case 'socializingFrequency':
          socializingFrequency = value as String?;
        case 'weekendLifestyle':
          weekendLifestyle = value as String?;
        case 'smokingPreference':
          smokingPreference = value as String?;
        case 'alcoholPreference':
          alcoholPreference = value as String?;
        case 'workLifeBalance':
          workLifeBalance = value as String?;
        // Step 8 — Relationship Prefs
        case 'relationshipIntention':
          relationshipIntention = value as String?;
        case 'preferredAgeMin':
          preferredAgeMin = (value as num).toInt();
        case 'preferredAgeMax':
          preferredAgeMax = (value as num).toInt();
        case 'preferredDistanceKm':
          preferredDistanceKm = (value as num).toInt();
        case 'preferredGenders':
          preferredGenders = List<String>.from(value as List);
        case 'relationshipPace':
          relationshipPace = value as String?;
        case 'communicationPreference':
          communicationPreference = value as String?;
        case 'idealFirstDate':
          idealFirstDate = value as String?;
        case 'relationshipValues':
          relationshipValues = List<String>.from(value as List);
        case 'partnerQualities':
          partnerQualities = List<String>.from(value as List);
        case 'dealBreakers':
          dealBreakers = List<String>.from(value as List);
        case 'futureGoals':
          futureGoals = value as String?;
        // Step 9 — Social Discovery
        case 'friendshipEnabled':
          friendshipEnabled = value as bool;
        case 'datingEnabled':
          datingEnabled = value as bool;
        case 'travelCompanionEnabled':
          travelCompanionEnabled = value as bool;
        case 'activityPartnerEnabled':
          activityPartnerEnabled = value as bool;
        case 'creativeCollabEnabled':
          creativeCollabEnabled = value as bool;
        case 'networkingEnabled':
          networkingEnabled = value as bool;
        case 'localCirclesEnabled':
          localCirclesEnabled = value as bool;
        case 'communityEnabled':
          communityEnabled = value as bool;
        case 'eventParticipation':
          eventParticipation = value as bool;
        case 'sharedInterestConnections':
          sharedInterestConnections = value as bool;
        // Step 10 — Physical Profile
        case 'heightCm':
          heightCm = value as String?;
        case 'hairColor':
          hairColor = value as String?;
        case 'eyeColor':
          eyeColor = value as String?;
        case 'fashionStyles':
          fashionStyles = List<String>.from(value as List);
        case 'fitnessInterests':
          fitnessInterests = List<String>.from(value as List);
        case 'appearanceTags':
          appearanceTags = List<String>.from(value as List);
        // Step 11 — Photos
        case 'photos':
          photos = List<String>.from(value as List);
        case 'photoCaptions':
          photoCaptions = List<String>.from(value as List);
        case 'primaryPhotoIndex':
          primaryPhotoIndex = (value as num).toInt();
        // Step 12 — Voice & Video
        case 'voiceIntroPath':
          voiceIntroPath = value as String?;
        case 'videoIntroPath':
          videoIntroPath = value as String?;
        // Step 13 — Prompts
        case 'prompts':
          prompts = Map<int, String>.from(value as Map);
        // Step 14 — Privacy
        case 'profileVisibility':
          profileVisibility = value as String?;
        case 'photoVisibility':
          photoVisibility = value as String?;
        case 'ageVisible':
          ageVisible = value as bool?;
        case 'genderVisible':
          genderVisible = value as String?;
        case 'pronounsVisible':
          pronounsVisible = value as String?;
        case 'interestsVisible':
          interestsVisible = value as String?;
        case 'lifestyleVisible':
          lifestyleVisible = value as String?;
        case 'onlineStatus':
          onlineStatus = value as bool?;
        case 'approximateDistance':
          approximateDistance = value as bool?;
        case 'discoverability':
          discoverability = value as String?;
        case 'messagePermissions':
          messagePermissions = value as String?;
        // Step 15 — Consent
        case 'consentTerms':
          consentTerms = value as bool;
        case 'consentPrivacy':
          consentPrivacy = value as bool;
        case 'consentMatching':
          consentMatching = value as bool;
        case 'consentUpdates':
          consentUpdates = value as bool;
      }
    });
    notifyListeners();
  }

  // ── Step 1 — Account Setup ──────────────────────────────────────────────
  String? fullName;
  String? displayName;
  String? email;
  String? phone;
  String? username;
  String? instagramId;

  // ── Step 2 — Age Eligibility ────────────────────────────────────────────
  DateTime? dateOfBirth;
  String? parentGuardianEmail;

  int? get age {
    if (dateOfBirth == null) return null;
    final now = DateTime.now();
    int a = now.year - dateOfBirth!.year;
    if (now.month < dateOfBirth!.month ||
        (now.month == dateOfBirth!.month && now.day < dateOfBirth!.day)) {
      a--;
    }
    return a;
  }

  // ── Step 3 — Personal Info ──────────────────────────────────────────────
  String? gender;
  String? pronouns;
  String? city;
  String? state;
  String? country;
  String? hometown;
  List<String> languages = [];
  String? education;
  String? profession;
  String? industry;
  String? jobTitle;
  String? workMode;
  String? headline;

  // ── Step 4 — About Me ───────────────────────────────────────────────────
  String? shortBio;
  String? personalIntro;
  String? aboutMe;
  String? thingsIEnjoy;
  String? personalStrengths;
  String? whatMakesHappy;
  String? idealWeekend;
  String? whatPeopleKnow;
  String? bio;

  // ── Step 5 — Personality ────────────────────────────────────────────────
  String? energyType;
  double calmVsEnergetic = 3.0;
  double spontaneousVsPlanner = 3.0;
  double socialVsPrivate = 3.0;
  double creativeVsAnalytical = 3.0;
  double emotionalVsPractical = 3.0;
  String? communicationStyle;
  String? conflictStyle;
  String? socialEnergy;
  List<String> loveLanguages = [];
  List<String> personalValues = [];

  // ── Step 6 — Interests ──────────────────────────────────────────────────
  List<String> interests = [];
  List<String> favouriteInterests = [];
  List<String> customInterests = [];

  // ── Step 7 — Lifestyle ──────────────────────────────────────────────────
  String? routineType;
  String? fitnessFrequency;
  List<String> foodPreferences = [];
  String? petPreference;
  String? travelFrequency;
  String? socializingFrequency;
  String? weekendLifestyle;
  String? smokingPreference;
  String? alcoholPreference;
  String? workLifeBalance;

  // ── Step 8 — Relationship Prefs ─────────────────────────────────────────
  String? relationshipIntention;
  int preferredAgeMin = 21;
  int preferredAgeMax = 35;
  int preferredDistanceKm = 50;
  List<String> preferredGenders = [];
  String? relationshipPace;
  String? communicationPreference;
  String? idealFirstDate;
  List<String> relationshipValues = [];
  List<String> partnerQualities = [];
  List<String> dealBreakers = [];
  String? futureGoals;

  // ── Step 9 — Social Discovery ───────────────────────────────────────────
  bool friendshipEnabled = false;
  bool datingEnabled = false;
  bool travelCompanionEnabled = false;
  bool activityPartnerEnabled = false;
  bool creativeCollabEnabled = false;
  bool networkingEnabled = false;
  bool localCirclesEnabled = false;
  bool communityEnabled = false;
  bool eventParticipation = false;
  bool sharedInterestConnections = false;

  // ── Step 10 — Physical Profile ──────────────────────────────────────────
  String? heightCm;
  String? hairColor;
  String? eyeColor;
  List<String> fashionStyles = [];
  List<String> fitnessInterests = [];
  List<String> appearanceTags = [];

  // ── Step 11 — Photos ────────────────────────────────────────────────────
  List<String> photos = [];
  List<String> photoCaptions = [];
  int primaryPhotoIndex = 0;

  // ── Step 12 — Voice & Video ─────────────────────────────────────────────
  String? voiceIntroPath;
  String? videoIntroPath;

  // ── Step 13 — Prompts ───────────────────────────────────────────────────
  Map<int, String> prompts = {};

  // ── Step 14 — Privacy ───────────────────────────────────────────────────
  String? profileVisibility = 'connections';
  String? photoVisibility = 'connections';
  bool? ageVisible = true;
  String? genderVisible = 'visible';
  String? pronounsVisible = 'connections';
  String? interestsVisible = 'visible';
  String? lifestyleVisible = 'connections';
  bool? onlineStatus = true;
  bool? approximateDistance = true;
  String? discoverability = 'discoverable';
  String? messagePermissions = 'connections';

  // ── Step 15 — Consent ───────────────────────────────────────────────────
  bool consentTerms = false;
  bool consentPrivacy = false;
  bool consentMatching = false;
  bool consentUpdates = false;
}
