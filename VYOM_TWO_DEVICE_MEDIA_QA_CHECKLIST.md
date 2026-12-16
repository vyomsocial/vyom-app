# VYOM Two-Device Media QA Checklist

- [ ] Account A sends JPG/PNG/WebP to Account B.
- [ ] Account B opens the image after Realtime delivery and after reopening chat.
- [ ] Account A sends MP4/MOV; Account B plays it.
- [ ] Account A sends a PDF; Account B opens it through a signed URL.
- [ ] Oversized and unsupported files are rejected.
- [ ] Network failure shows a bounded Retry action without duplicate messages.
- [ ] Conversation switching during upload does not misroute the attachment.
- [ ] A non-member cannot read or upload to another conversation's path.
- [ ] Logout, backgrounding, and expired signed URL behavior are tested.

No checkbox is marked complete without two physical Android devices and two separate accounts.
