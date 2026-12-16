# VYOM Chat Media Final Verification

## Original problem

Chat media could fail after selection or upload and did not expose a document picker.

## Current implementation

- Images and videos continue using the private `chat-media` bucket.
- PDF documents are selected through `file_picker`, validated by `StorageMediaService`, uploaded under `chat/<conversation>/<sender>/<uuid>.<ext>`, and represented as `[DOCUMENT]` messages.
- Failed uploads remove only the newly generated orphan path and retain bounded retry behavior.
- The composer now displays upload progress from the shared upload service while attachment sending is active.
- Recipients resolve private references through short-lived signed URLs.

## Verification status

Source regression coverage was added. Flutter runtime tests, two-device delivery, and remote Storage policy checks remain environment-dependent and are not claimed as passed.
