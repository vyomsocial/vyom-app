ALTER TABLE public.user_notifications
  DROP CONSTRAINT user_notifications_event_type_check;

ALTER TABLE public.user_notifications
  ADD CONSTRAINT user_notifications_event_type_check
  CHECK (
    event_type = ANY (ARRAY[
      'friend_request'::text,
      'friend_accepted'::text,
      'direct_message'::text,
      'community_comment'::text,
      'community_like'::text,
      'event_rsvp'::text,
      'vibe_reel_like'::text,
      'vibe_reel_comment'::text,
      'support_reply'::text
    ])
  );
