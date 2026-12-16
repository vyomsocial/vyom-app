import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';

class _CodexPolicySection {
  final String heading;
  final String body;

  const _CodexPolicySection({required this.heading, required this.body});
}

class _CodexPolicyDocument {
  final String id;
  final String title;
  final String subtitle;
  final String updatedAt;
  final IconData icon;
  final List<_CodexPolicySection> sections;

  const _CodexPolicyDocument({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.updatedAt,
    required this.icon,
    required this.sections,
  });
}

/// VYOM Codex — Central Legal, Safety & Policy Hub
/// Displays all VYOM policy & governance pages in a vertical list,
/// each opening a full-length detailed policy document.
class CodexScreen extends StatelessWidget {
  final int initialTab; // 0: All Policies, 1: Safety, 2: Privacy

  const CodexScreen({super.key, this.initialTab = 0});

  static const List<_CodexPolicyDocument> _policies = [
    _CodexPolicyDocument(
      id: 'about',
      title: 'About VYOM',
      subtitle: 'Our mission, platform architecture, safety-by-design, and connection philosophy',
      updatedAt: 'Effective December 2026',
      icon: Icons.info_outline_rounded,
      sections: [
        _CodexPolicySection(
          heading: '1. Who We Are & Platform Mission',
          body: 'VYOM is a modern social discovery, interest-based community, and intentional connection platform built to restore authenticity, emotional clarity, and mutual respect to digital relationships. Rather than encouraging mindless swiping or algorithmically addictive feeds, VYOM brings together curated member discovery, interest-driven Communities, short-form Vibe storytelling, Smart Date Planning, and optional AI-assisted compatibility insights inside a single cohesive ecosystem.',
        ),
        _CodexPolicySection(
          heading: '2. Our Core Connection Philosophy',
          body: 'We believe lasting connections—whether romantic, creative, or platonic—grow from shared values, transparent intentions, and real-world conversation. Every surface on VYOM is crafted to encourage thoughtful self-expression: structured personality and love-language prompts, voice personality introductions, verified creator spotlights, local public venues in Date Planner, and respectful one-on-one messaging.',
        ),
        _CodexPolicySection(
          heading: '3. Safety-by-Design & Age-Tiered Architecture',
          body: 'VYOM enforces strict age eligibility and server-side isolation. Adults (18+) have access to full discovery and dating experiences, while safeguarded Teen Mode (12–17) is strictly isolated from adult discovery, romantic/dating features, and unconsented messaging, with parental/guardian consent tracking. Users under 12 are strictly prohibited from registering or using the platform.',
        ),
        _CodexPolicySection(
          heading: '4. AI as an Assistant, Never a Replacement',
          body: 'VYOM Intelligence Programs (including SoulMatch, Compatibility Insights, and AI Wingman) exist to help you articulate your authentic voice and discover compatible people faster. Our AI tools never impersonate you, never send messages automatically without your explicit tap, and never lock you out of human choice.',
        ),
        _CodexPolicySection(
          heading: '5. Data Protection & Transparency',
          body: 'VYOM operates with strict data minimization, transparent consent controls, zero third-party ad-broker tracking, and active human-plus-automated moderation. You can review your profile data, export records, manage AI consent toggles in Settings, and permanently delete your account at any time.',
        ),
        _CodexPolicySection(
          heading: '6. Support & Contact',
          body: 'Questions, safety reports, or partnership inquiries can be submitted directly through the in-app Help Center & Concierge or via our official support channels listed on our Google Play Store listing.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'privacy',
      title: 'Privacy Policy',
      subtitle: 'Google Play Data Safety disclosures, collection, processing, retention & user rights',
      updatedAt: 'Last Updated: December 2026 • Google Play Data Safety, GDPR, CCPA & India DPDP Compliant',
      icon: Icons.privacy_tip_outlined,
      sections: [
        _CodexPolicySection(
          heading: '1. Information You Provide Directly',
          body:
              'When you register and build your VYOM profile, we collect only the information needed to operate your account and social experience:\n'
              '• Account & Identity Data: Email address, optional phone number, OAuth provider identifier (e.g., Google Sign-In), date of birth (stored privately for server-side age eligibility), and parent/guardian email when required for Teen Mode (12–17).\n'
              '• Profile & Preference Data: Display name, username, gender, pronouns, city/location label, profession, biography, interests, relationship intentions, personality quiz responses, and prompts.\n'
              '• User-Generated Content (UGC): Photos, videos, voice personality clips, Explore/Community posts, Vibe reels, poll votes, and 1-on-1 chat messages or attachments you choose to share.',
        ),
        _CodexPolicySection(
          heading: '2. Automatically Collected & Technical Information',
          body: 'To maintain service stability, prevent fraud, and deliver real-time messaging and WebRTC calls, our servers process standard technical metadata including device model, operating system version, app version, crash diagnostics, IP-derived region, and encrypted authentication session tokens. Precise GPS coordinates are never displayed or broadcast to other members; discovery uses approximate distance bands or city-level labels.',
        ),
        _CodexPolicySection(
          heading: '3. Biometric & Selfie Verification Data',
          body: 'If you choose to complete optional identity verification, selfie or liveness media is stored in restricted, private verification storage solely to confirm account authenticity and prevent bots, impersonation, and catfishing. Verification media is never used for advertising, never sold, and never shared with third-party data brokers.',
        ),
        _CodexPolicySection(
          heading: '4. How We Use Your Data',
          body:
              'We process your personal data strictly to:\n'
              '• Authenticate your account, enforce age-tier isolation, and maintain session security.\n'
              '• Display your profile, posts, and Vibe reels according to your chosen visibility settings.\n'
              '• Power Connect Requests, Follow graphs, real-time 1-on-1 messaging, voice/video calls, and push notifications.\n'
              '• Generate optional AI compatibility insights and conversation starters only when you have consented in Settings.\n'
              '• Enforce Community Guidelines, detect spam/CSAE, and comply with applicable laws.',
        ),
        _CodexPolicySection(
          heading: '5. Device Permissions & Just-In-Time Consent',
          body:
              'VYOM requests device permissions only for features you actively choose to use:\n'
              '• Approximate Location: Used to surface nearby members and real Date Planner venues near you. Exact GPS coordinates are never shared with other users.\n'
              '• Camera: Used for optional selfie/video identity verification, taking photos, and video calls.\n'
              '• Microphone: Used for voice/video calls and voice features.\n'
              '• Photos / Media Library: Accessed only when you explicitly pick a photo, video, audio clip, or document to upload. VYOM never scans your device gallery in the background.\n'
              '• Notifications: Used for new messages, connect requests, and incoming calls. You can revoke any permission anytime in Android/iOS system settings.',
        ),
        _CodexPolicySection(
          heading: '6. Security, Encryption & Infrastructure Providers',
          body: 'All network traffic between the VYOM app and our backend is encrypted in transit using TLS/HTTPS, and stored data is protected at rest with industry-standard encryption and Row-Level Security (RLS) policies. We use vetted infrastructure providers (such as Supabase for database/auth/storage, Cloudflare R2 for media delivery, and Firebase Cloud Messaging for notifications) under strict data-processing agreements.',
        ),
        _CodexPolicySection(
          heading: '7. Zero-Sale & Zero Ad-Tracker Promise',
          body: 'VYOM does NOT sell, rent, or trade your personal data, photos, voice clips, location, or private messages to any third party, advertiser, or data broker. VYOM does not embed third-party cross-app behavioral advertising SDKs. Information is disclosed only when required by valid legal process or to prevent imminent harm.',
        ),
        _CodexPolicySection(
          heading: '8. Data Retention & Account Deletion',
          body: 'You retain full control over your data. You can edit or delete individual posts, switch visibility to Private Discovery Mode, clear messages, or request complete account deletion directly in-app via Settings → Privacy & Data Rights Center (and via our web deletion request channel). Upon verified deletion, personal profile records, matches, swipes, messages, and uploaded media are permanently purged within 24–72 hours, except where minimal safety/fraud logs are required by law.',
        ),
        _CodexPolicySection(
          heading: '9. Children’s Privacy & Teen Safeguards',
          body: 'VYOM strictly prohibits anyone under the age of 12 from creating an account or submitting personal data. Accounts aged 12–17 are placed in safeguarded Teen Mode with parental consent tracking and strict isolation from adult accounts. If we learn an under-12 user has registered, the account and data are immediately restricted and removed.',
        ),
        _CodexPolicySection(
          heading: '10. Policy Updates & Contact',
          body: 'We may update this Privacy Policy to reflect new features or legal requirements. Material changes will be notified in-app. For privacy questions, contact our Data Protection & Grievance team via the in-app Help Center.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'terms',
      title: 'Terms of Service',
      subtitle: 'Legal terms governing account eligibility, user content, conduct, billing & liability',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.gavel_rounded,
      sections: [
        _CodexPolicySection(
          heading: '1. Acceptance of Terms & Eligibility',
          body: 'By downloading, installing, or using VYOM, you agree to be legally bound by these Terms of Service and all policies in the VYOM Codex. You must be at least 12 years old to use VYOM’s safeguarded Teen Mode (with valid parent/guardian email consent) and at least 18 years old to access Adult Mode, dating features, and adult discovery.',
        ),
        _CodexPolicySection(
          heading: '2. Account Security & One-Person Rule',
          body: 'You are responsible for maintaining the confidentiality of your login credentials and all activity under your account. Creating fake, automated, bot, duplicate, or impersonation accounts is strictly prohibited. Creator profile claims require identity verification; unauthorized claims result in immediate suspension.',
        ),
        _CodexPolicySection(
          heading: '3. User-Generated Content (UGC) & License',
          body: 'You retain ownership of all photos, videos, audio clips, text, and comments you upload to VYOM. By posting content publicly on Discover, Explore, Community, or Vibe, you grant VYOM a worldwide, non-exclusive, royalty-free, revocable license to host, store, transcode, and display that content solely to operate, moderate, and improve the service. Deleting content or your account terminates this license for future display.',
        ),
        _CodexPolicySection(
          heading: '4. Prohibited Conduct & Zero-Tolerance Rules',
          body: 'You agree NOT to: (a) harass, bully, stalk, threaten, defame, or intimidate any member; (b) upload sexually explicit, non-consensual intimate imagery, CSAM/CSAE, extreme violence, hate speech, or illegal content; (c) solicit money, run financial/crypto scams, promote escorting, or send commercial spam; (d) scrape, reverse-engineer, bypass age gates/RLS, or interfere with platform security.',
        ),
        _CodexPolicySection(
          heading: '5. AI Features & Automated Moderation',
          body: 'Optional AI features (SoulMatch, AI Wingman, compatibility insights) generate suggestions based on consented inputs. Automated and human moderation systems review flagged content and reports to protect community safety.',
        ),
        _CodexPolicySection(
          heading: '6. Subscriptions & Google Play Billing',
          body: 'Optional paid memberships (VIP & Elite) are billed through Google Play Billing (or Apple App Store where applicable). By purchasing a subscription, you authorize recurring billing until canceled in your store subscription settings at least 24 hours before renewal.',
        ),
        _CodexPolicySection(
          heading: '7. Intellectual Property & Takedown Notices',
          body: 'The VYOM name, logo, UI design, and software are proprietary intellectual property. If you believe content on VYOM infringes your copyright or trademark, submit a takedown notice via the in-app Help Center for prompt review.',
        ),
        _CodexPolicySection(
          heading: '8. Termination & Account Suspension',
          body: 'You may delete your account anytime from Settings. VYOM reserves the right to suspend, restrict, or permanently terminate any account without prior notice if we determine a violation of these Terms, Community Guidelines, Child Safety standards, or applicable law has occurred.',
        ),
        _CodexPolicySection(
          heading: '9. Limitation of Liability & Governing Law',
          body: 'To the maximum extent permitted by applicable law, VYOM is not liable for indirect, incidental, or consequential damages arising from user interactions or third-party services. These Terms are governed by applicable laws in the operating jurisdiction without prejudice to mandatory consumer protection rights.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'disclaimer',
      title: 'Platform Disclaimer',
      subtitle: 'Disclaimers on AI compatibility, user representations, venues & offline meetings',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.warning_amber_rounded,
      sections: [
        _CodexPolicySection(
          heading: '1. General Information & Service Availability',
          body: 'VYOM is provided on an "AS IS" and "AS AVAILABLE" basis without warranties of any kind, express or implied, including merchantability, fitness for a particular purpose, or uninterrupted uptime. Temporary maintenance or network disruptions may occur.',
        ),
        _CodexPolicySection(
          heading: '2. AI Compatibility & Astrological Insights',
          body: 'Compatibility scores, SoulMatch percentages, Synastry Heatmaps, personality archetypes, and AI Wingman suggestions are provided solely for informational, conversational, and entertainment purposes. They are not psychological, therapeutic, medical, or legal advice and do not guarantee relationship compatibility or outcomes.',
        ),
        _CodexPolicySection(
          heading: '3. User-Generated Content & Member Representations',
          body: 'VYOM does not conduct criminal background checks or government registry screenings on members. While we offer selfie verification and active moderation, we cannot guarantee the accuracy, completeness, or truthfulness of user-submitted bios, photos, or messages. Always exercise independent judgment.',
        ),
        _CodexPolicySection(
          heading: '4. Third-Party Venues & Date Planner Listings',
          body: 'Cafes, restaurants, parks, and event venues displayed in Date Planner or Discover are owned and operated by independent third parties. VYOM is not responsible for venue hours, pricing, food/service quality, accessibility, or physical safety at external locations.',
        ),
        _CodexPolicySection(
          heading: '5. Emergency & Safety Disclaimer',
          body: 'In-app tools such as Date Safety Check-In and Discreet Exit are convenience aids and do NOT replace emergency services. In any real-world emergency, immediately contact local police or emergency responders.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'community',
      title: 'Community Guidelines',
      subtitle: 'Google Play UGC standards for authentic media, consent, zero hate & moderation',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.groups_outlined,
      sections: [
        _CodexPolicySection(
          heading: '1. Be Authentic & Honest',
          body: 'Use real, recent photos of yourself and provide accurate personal details. Do not impersonate another person, celebrity, or organization, and do not upload AI-generated deepfakes pretending to be real photos of you.',
        ),
        _CodexPolicySection(
          heading: '2. Respect Consent & Personal Boundaries',
          body: 'Every "No", pass, unmatch, or block is final. Never repeatedly message or harass someone who declined your Connect Request or blocked you. Never share another member’s private photos, phone number, address, or private chat screenshots without explicit consent.',
        ),
        _CodexPolicySection(
          heading: '3. Zero Tolerance for Hate Speech, Harassment & Bullying',
          body: 'VYOM maintains strict zero tolerance for hate speech, slurs, harassment, threats, doxxing, or discrimination based on race, ethnicity, nationality, religion, caste, gender, sexual orientation, age, or disability.',
        ),
        _CodexPolicySection(
          heading: '4. Nudity, Sexual Content & Exploitation',
          body: 'Sexually explicit content, pornography, non-consensual sexual imagery, sexual solicitation, escorting, and any form of sexual exploitation are strictly prohibited across profiles, posts, Vibe reels, and messages.',
        ),
        _CodexPolicySection(
          heading: '5. Financial Scams, Crypto & Commercial Spam',
          body: 'Asking other members for money, gift cards, loans, or crypto/forex/investment deposits, as well as multi-level marketing, pyramid schemes, and automated bot spam, will result in immediate permanent account termination.',
        ),
        _CodexPolicySection(
          heading: '6. In-App Reporting, Blocking & 24-Hour Moderation SLA',
          body: 'In compliance with Google Play User-Generated Content (UGC) standards, every profile, post, reel, comment, and chat includes instant Report, Mute, and Block controls. Blocking immediately hides the user and their content from your feed. Our Trust & Safety team reviews high-severity reports within 24 hours and removes violating content promptly.',
        ),
        _CodexPolicySection(
          heading: '7. Enforcement & Appeals',
          body: 'Violations may result in content removal, feature restrictions, temporary suspension, or permanent account bans. If you believe an enforcement action was made in error, you may submit an appeal through the Help Center.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'safety',
      title: 'Safety & Trust Policy',
      subtitle: 'In-app protection tools, date check-ins, verification & offline meeting safety',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.shield_outlined,
      sections: [
        _CodexPolicySection(
          heading: '1. In-App Protection & Privacy Controls',
          body: 'VYOM equips you with instant Mute, Block, Report User, Private Discovery Mode, Discreet Exit (simulated call screen), and Date Safety Check-In (save a trusted contact and venue note). Blocking a user immediately severs visibility and messaging.',
        ),
        _CodexPolicySection(
          heading: '2. Identity & Selfie Verification',
          body: 'Verified badges confirm a member has completed our selfie verification check. While verification significantly reduces impersonation and fake profiles, remain thoughtful and report any suspicious behavior.',
        ),
        _CodexPolicySection(
          heading: '3. Offline Meeting Safety Checklist',
          body:
              'When meeting someone in person for the first time:\n'
              '• Keep early conversations inside VYOM until you feel genuinely comfortable.\n'
              '• Always meet in well-lit, busy public places (cafes, restaurants, public events).\n'
              '• Arrange your own independent transportation to and from the venue.\n'
              '• Use Date Safety Check-In or share your live itinerary with a trusted friend or family member.\n'
              '• Never share financial credentials, OTPs, or send money to anyone you meet online.',
        ),
        _CodexPolicySection(
          heading: '4. Teen Mode (12–17) Safeguards',
          body: 'Members aged 12–17 are automatically placed in Teen Mode with strict server-side isolation from adult profiles, disabled adult/dating features, and parent/guardian consent tracking.',
        ),
        _CodexPolicySection(
          heading: '5. Urgent Safety Escalation',
          body: 'If you experience harassment, threats, or feel unsafe, block the user immediately and submit a priority report via the profile menu or Help Center. For immediate physical danger, contact local emergency services.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'cookies',
      title: 'Cookie & Tracking Policy',
      subtitle: 'How local storage, auth sessions, preferences & diagnostics work on your device',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.cookie_outlined,
      sections: [
        _CodexPolicySection(
          heading: '1. Essential Session & Authentication Storage',
          body: 'VYOM uses encrypted local storage (Android Keystore / iOS Keychain via Flutter Secure Storage and SharedPreferences) to store authentication tokens, keep you signed in securely, and preserve your onboarding progress.',
        ),
        _CodexPolicySection(
          heading: '2. Preference & Performance Caching',
          body: 'We cache non-sensitive UI preferences (such as Discovery filters, mute states, theme mode, joined weekly challenges, and AI consent choices) and media thumbnails locally so the app responds smoothly and respects your settings.',
        ),
        _CodexPolicySection(
          heading: '3. No Third-Party Cross-App Ad Tracking',
          body: 'VYOM does not use third-party advertising cookies, device-fingerprinting trackers, or cross-app ad networks to follow you across other apps or websites.',
        ),
        _CodexPolicySection(
          heading: '4. Diagnostics & Reliability Logs',
          body: 'Minimal technical error diagnostics may be processed to detect crashes, network timeouts, or playback errors without harvesting your private messages or gallery.',
        ),
        _CodexPolicySection(
          heading: '5. Managing & Clearing Stored Data',
          body: 'You can toggle AI personalization anytime in Settings → AI & Privacy, sign out to clear active session tokens, or clear app storage / uninstall to remove local caches.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'refund',
      title: 'Subscription & Refund Policy',
      subtitle: 'Google Play Billing terms for VIP & Elite memberships, auto-renewal & refunds',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.workspace_premium_outlined,
      sections: [
        _CodexPolicySection(
          heading: '1. Free Core Experience vs. Optional Paid Tiers',
          body: 'Creating a VYOM profile, browsing Discover/Explore/Community/Vibe, sending Connect Requests, following members, and 1-on-1 messaging are available without a paid subscription. Optional VIP and Elite memberships unlock enhanced discovery filters, extended 30-day Profile Insights, Profile Studio premium styles, and priority experiences.',
        ),
        _CodexPolicySection(
          heading: '2. Google Play Billing & Auto-Renewal',
          body: 'All in-app subscriptions on Android are processed securely through Google Play Billing. Payment is charged to your Google Play account upon confirmation of purchase. Subscriptions automatically renew at the end of each billing cycle (weekly, monthly, or annual) unless canceled at least 24 hours before the current period ends.',
        ),
        _CodexPolicySection(
          heading: '3. How to Cancel or Manage Subscriptions',
          body: 'Deleting your VYOM account or uninstalling the app does NOT automatically cancel an active Google Play subscription. To cancel or change your plan, open Google Play Store → Profile → Payments & subscriptions → Subscriptions → VYOM → Cancel subscription.',
        ),
        _CodexPolicySection(
          heading: '4. Price Changes & Grace Periods',
          body: 'If subscription pricing changes, Google Play will notify you in advance as required by store policy, giving you the opportunity to cancel before the new price takes effect.',
        ),
        _CodexPolicySection(
          heading: '5. Refunds & Statutory Rights',
          body: 'Purchases processed via Google Play Store are governed by Google Play’s official refund policies. Within eligible windows, you can request a refund directly through Google Play Order History or report a billing issue via VYOM Help Center with your GPA order ID. Mandatory local consumer cooling-off rights remain unaffected.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'child_safety',
      title: 'Child Safety & CSAE Policy',
      subtitle: 'Google Play Child Safety Standards, Teen Mode isolation & zero-tolerance CSAE policy',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.no_accounts_outlined,
      sections: [
        _CodexPolicySection(
          heading: '1. Strict Age Gate & Under-12 Prohibition',
          body: 'VYOM strictly prohibits individuals under the age of 12 from registering, accessing, or submitting any information on the platform. Server-side date-of-birth verification (`verify_my_dob_v2`) immediately restricts any under-12 submission and places the account under safety review.',
        ),
        _CodexPolicySection(
          heading: '2. Safeguarded Teen Mode (12–17) & Isolation',
          body: 'Members aged 12–17 require a valid parent/guardian email and are strictly isolated in Teen Mode via database Row-Level Security (RLS). Teen accounts cannot appear in adult discovery, cannot message or connect with adult (18+) accounts, and cannot access adult dating features.',
        ),
        _CodexPolicySection(
          heading: '3. Absolute Zero Tolerance for CSAM & CSAE',
          body: 'VYOM enforces a zero-tolerance policy against Child Sexual Abuse Material (CSAM), Child Sexual Exploitation and Abuse (CSAE), grooming, sextortion, or any endangerment of minors. Any account, media, or message violating this policy is immediately terminated and preserved for legal reporting.',
        ),
        _CodexPolicySection(
          heading: '4. Mandatory Reporting to Authorities (NCMEC)',
          body: 'Confirmed or suspected CSAM/CSAE incidents are promptly reported to the National Center for Missing & Exploited Children (NCMEC CyberTipline) and relevant law enforcement agencies in accordance with applicable child-safety laws and Google Play Child Safety Standards.',
        ),
        _CodexPolicySection(
          heading: '5. How to Report Child Safety Concerns',
          body: 'Users can immediately report any suspicious profile, message, or media using the in-app Report button (selecting Underage / Child Safety) or through the Help Center. Reports involving minor safety receive highest-priority immediate review.',
        ),
      ],
    ),
    _CodexPolicyDocument(
      id: 'grievance',
      title: 'Data Rights & Grievance Redressal',
      subtitle: 'Access, correction, account deletion & Grievance Officer contact under GDPR / DPDP',
      updatedAt: 'Last Updated: December 2026',
      icon: Icons.support_agent_rounded,
      sections: [
        _CodexPolicySection(
          heading: '1. Your Statutory Privacy & Data Rights',
          body:
              'Under applicable data protection laws—including the EU/UK GDPR, California CCPA/CPRA, and India’s Digital Personal Data Protection (DPDP) Act—you have the right to:\n'
              '• Access: Request confirmation and a readable copy of personal data we hold about you.\n'
              '• Correction: Update inaccurate or incomplete profile details.\n'
              '• Consent Withdrawal: Turn off optional AI personalization or Private Discovery Mode anytime.\n'
              '• Erasure: Request permanent deletion of your account, profile, messages, and media.',
        ),
        _CodexPolicySection(
          heading: '2. Self-Service Controls & Account Deletion',
          body: 'Most updates, post deletions, and privacy controls are available directly in Edit Profile, Private Discovery Mode, Settings → AI & Privacy, and Privacy & Data Rights Center. Permanent account deletion can be triggered directly inside Settings (and via our external deletion request link) without needing to contact support.',
        ),
        _CodexPolicySection(
          heading: '3. Grievance Officer & Resolution Timelines',
          body: 'For formal privacy requests, copyright/IP takedowns, urgent safety escalations, or unresolved complaints, contact the VYOM Trust & Grievance Officer via the in-app Help Center & Concierge. We acknowledge grievances within 24–48 hours and resolve verified statutory or takedown requests within legally mandated timelines (typically 15–30 days).',
        ),
        _CodexPolicySection(
          heading: '4. Law Enforcement & Legal Process',
          body: 'VYOM responds to valid court orders, subpoenas, and lawful government requests while verifying scope and protecting member rights against overbroad disclosures.',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Vyom Codex',
          style: AppTextStyles.titleSm(color: AppColors.onSurface)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.gutter,
          12,
          AppDimensions.gutter,
          32,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.softRose,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VYOM Legal, Safety & Policy Hub',
                  style: AppTextStyles.titleSm(color: AppColors.primary)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Read all official VYOM policies, guidelines, disclaimers, and data rights documents below.',
                  style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant)
                      .copyWith(height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(_policies.length, (index) {
            final doc = _policies[index];
            final isHighlighted =
                (initialTab == 1 && doc.id == 'safety') ||
                (initialTab == 2 && doc.id == 'privacy');

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _CodexPolicyDetailPage(document: doc),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isHighlighted
                          ? AppColors.primary
                          : AppColors.outlineVariant.withValues(alpha: 0.7),
                      width: isHighlighted ? 1.4 : 0.8,
                    ),
                    boxShadow: AppDimensions.softShadow,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.softRose,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          doc.icon,
                          color: AppColors.primary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc.title,
                              style:
                                  AppTextStyles.titleSm(
                                    color: AppColors.onSurface,
                                  ).copyWith(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              doc.subtitle,
                              style: AppTextStyles.bodySm(
                                color: AppColors.onSurfaceVariant,
                              ).copyWith(fontSize: 12),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.mutedText,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CodexPolicyDetailPage extends StatelessWidget {
  final _CodexPolicyDocument document;

  const _CodexPolicyDetailPage({required this.document});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          document.title,
          style: AppTextStyles.titleSm(color: AppColors.onSurface)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.gutter,
          14,
          AppDimensions.gutter,
          36,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.outlineVariant.withValues(alpha: 0.7),
              ),
              boxShadow: AppDimensions.softShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.softRose,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(document.icon, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.title,
                        style: AppTextStyles.titleSm(color: AppColors.onSurface)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        document.updatedAt,
                        style: AppTextStyles.labelSm(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...document.sections.map(
            (section) => Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.outlineVariant.withValues(alpha: 0.6),
                ),
                boxShadow: AppDimensions.softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.heading,
                    style: AppTextStyles.titleSm(color: AppColors.primary)
                        .copyWith(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    section.body,
                    style: AppTextStyles.bodyMd(
                      color: AppColors.onSurfaceVariant,
                    ).copyWith(height: 1.6, fontSize: 13.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
