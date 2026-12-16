# VYOM — `DatabaseService` Architecture Map (`P1-11`)

**File:** `lib/core/services/database_service.dart` (4,968 lines)

## Logical Domains
| Domain | Key Public Methods | Extraction Status |
|---|---|---|
| **1. Nearby Discovery & Locations** | `fetchNearbyProfiles`, `fetchSavedDiscoveryLocation`, `updateDiscoveryLocation`, `clearDiscoveryLocation` | **Extracted** -> `lib/repositories/nearby_discovery_repository.dart` (delegated via `DatabaseService`) |
| **2. Discover & BARG Profiles** | `fetchDiscoverProfiles`, `fetchBargProfiles`, `normalizeDiscoverPageRange`, `bargProfileToModel` | Planned (Facade preserved) |
| **3. Swipes, Connects & Follows** | `recordSwipe`, `sendConnectRequestDetailed`, `acceptFriendRequest`, `toggleFollow` | Planned |
| **4. Explore, Posts & Comments** | `fetchCommunityPosts`, `fetchBargPosts`, `fetchExploreComments`, `addExploreComment`, `toggleExplorePostLike`, `togglePostBookmark` | Planned |
| **5. Messaging & Presence** | `fetchConversations`, `getOrCreateConversation`, `subscribeToChatsLive`, `fetchUnreadMessagesCount`, `deleteConversationMessages`, `updateMyPresence` | Planned |
| **6. Communities & Circles** | `fetchCommunities`, `createCommunity`, `joinCommunity`, `fetchCommunityMessages` | Planned |
| **7. Trust, Safety & Reports** | `fetchTrustedContacts`, `addTrustedContact`, `removeTrustedContact`, `submitUserReport`, `submitVerificationMedia` | Planned |
| **8. Profile, Onboarding & Deletion** | `fetchCurrentProfile`, `isProfileComplete`, `deleteCurrentUserAccount`, `uploadProfileMedia` | Planned |
| **9. Calls & Notifications** | `startCall`, `updateCallStatus`, `fetchCallHistory` | Planned |
