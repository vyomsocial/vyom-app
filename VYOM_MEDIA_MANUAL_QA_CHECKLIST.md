# VYOM Media Manual QA Checklist (Two Authenticated Accounts)

*Note: Remote device QA was not executed in this environment and remains pending.*

1. **Chat Image**: Account A opens a conversation with Account B -> taps attachment -> selects JPG/PNG/WebP -> confirms preview -> verifies Account B receives and views the image.
2. **Chat Video**: Account A selects an MP4/MOV video (<= 25 MB, <= 60s) -> confirms preview -> verifies Account B opens and plays the video.
3. **Chat Persistence After Restart**: Both Account A and Account B force-close and reopen the app -> reopen chat -> verify image and video attachments load via fresh signed URLs.
4. **Chat Failure & Retry**: Account A enables airplane mode -> attempts media send -> verifies error SnackBar with `Retry` -> restores network -> taps `Retry` -> verifies single message sent (no duplicates).
5. **Profile Media**: Account A uploads a new avatar and cover photo in `EditProfileScreen` -> restarts app -> verifies updated avatar/cover across Profile, Discover, and Chat headers.
6. **Circle Post**: Account A opens `CreatePostScreen` -> attaches a photo -> publishes -> verifies post and image appear in Circle feed.
7. **Vibe Video**: Account A opens `VideoUploadScreen` -> selects MP4/MOV (<= 10 MB) -> publishes -> restarts app -> verifies video plays in Vibe Reels.
8. **Explore**: Account B opens Explore -> scrolls feed -> verifies authorized photos/videos load and blocked users' media is hidden.
9. **Stories**: Account A opens `ProfileStoriesScreen` -> uploads a story -> verifies 24h story renders and can be deleted.
10. **Private Circle Authorization**: Account B (non-member) attempts to access private Circle media -> verify access is denied by RLS.
