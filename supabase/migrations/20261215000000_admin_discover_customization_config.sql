-- Seed Discover Hero Slides, Sections, and Feature Card customization keys
-- in public.app_remote_config for live Admin Panel control.

INSERT INTO public.app_remote_config (key, enabled, value_text, description)
VALUES
  (
    'discover_hero_slides',
    true,
    '[{"badge":"FOR YOU","title1":"Discover something\n","accent":"meaningful.","subtitle":"People, places and experiences picked around your interests.","image":"assets/images/couple_welcome.webp"},{"badge":"AI RESONANCE","title1":"Curated with\n","accent":"AI resonance.","subtitle":"Compatibility insights & authentic connections near you.","image":"assets/images/elena_portrait.webp"},{"badge":"VIP ACCESS","title1":"Explore live\n","accent":"VIP moments.","subtitle":"Join intimate mixers, creative walks, and soulful salons.","image":"assets/images/maya_portrait.webp"}]',
    'JSON array of Discover hero banner slides (badge, title1, accent, subtitle, image)'
  ),
  (
    'discover_sections_config',
    true,
    '{"recommended":{"enabled":true,"title":"Recommended for You"},"featured_members":{"enabled":true,"title":"Featured Members"},"dating_modes":{"enabled":true,"title":"Dating Modes & Experiences"},"places_near_you":{"enabled":true,"title":"Places Near You"},"vibe_moments":{"enabled":true,"title":"Vibe Reels & Moments"},"soulmatch":{"enabled":true,"title":"SoulMatch & Compatibility"},"communities":{"enabled":true,"title":"Trending Communities"},"social_experiences":{"enabled":true,"title":"Social Experiences"},"premium_experiences":{"enabled":true,"title":"Premium Experiences"},"ecosystem_intelligence":{"enabled":true,"title":"VYOM Intelligence"},"ecosystem_connections":{"enabled":true,"title":"VYOM Connections"},"ecosystem_experiences":{"enabled":true,"title":"VYOM Experiences & Elite"},"ecosystem_trust":{"enabled":true,"title":"VYOM Trust & Safety"}}',
    'JSON map of Discover section visibility and custom titles'
  ),
  (
    'discover_feature_overrides',
    true,
    '{}',
    'JSON map keyed by route to enable/disable or override Discover feature cards (title, subtitle, cta, image)'
  )
ON CONFLICT (key) DO NOTHING;
