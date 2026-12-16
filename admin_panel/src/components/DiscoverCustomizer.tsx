"use client";

import React, { useEffect, useState } from "react";
import { Image as ImageIcon, LayoutGrid, Plus, Save, Sparkles, Trash2 } from "lucide-react";

type HeroSlide = {
  badge: string;
  title1: string;
  accent: string;
  subtitle: string;
  image: string;
};

type SectionConfig = Record<string, { enabled: boolean; title: string }>;
type FeatureOverride = Record<
  string,
  { enabled: boolean; title?: string; subtitle?: string; cta?: string; image?: string }
>;

type RemoteConfigRow = {
  key: string;
  enabled: boolean;
  value_text: string;
};

const KNOWN_FEATURES = [
  { route: "/blind-match", label: "Blind Match" },
  { route: "/secret-crush", label: "Secret Crush" },
  { route: "/speed-dating", label: "Speed Dating" },
  { route: "/chemistry-radar", label: "5-Axis Chemistry Radar" },
  { route: "/double-date", label: "Double Date" },
  { route: "/travel-mode", label: "Travel Discovery" },
  { route: "/voice-personality", label: "Voice Personality" },
  { route: "/conversation-games", label: "Conversation Games" },
  { route: "/daily-question", label: "Daily Question" },
  { route: "/shared-interest-rooms", label: "Shared Interest Rooms" },
  { route: "/vyom-wrapped", label: "VYOM Wrapped" },
  { route: "/date-planner", label: "Smart Date Planner" },
  { route: "/advanced-match-insights", label: "Advanced Match Insights" },
  { route: "/private-discovery-mode", label: "Private Discovery Mode" },
  { route: "/profile-insights", label: "Profile Insights" },
  { route: "/profile-studio", label: "Profile Studio" },
  { route: "/slow-dating", label: "Slow Dating Mode" },
  { route: "/soulmatch-preferences", label: "SoulMatch Weights" },
  { route: "/mystery-match", label: "Mystery Match Night" },
  { route: "/profile-stories", label: "Profile Storytelling" },
  { route: "/date-journal", label: "Date Memory Journal" },
  { route: "/travel-wishlist", label: "Shared Travel Horizons" },
  { route: "/love-languages", label: "Love Languages" },
  { route: "/concierge", label: "Bespoke Concierge" },
  { route: "/live-date-mode", label: "Live Date Mode" },
  { route: "/vip-events", label: "VIP Singles Mixers" },
  { route: "/video-verification", label: "3D Video Liveness" },
  { route: "/safety-companion", label: "SafeDate Companion" },
  { route: "/privacy-center", label: "Zero-Exposure Privacy" },
  { route: "/discreet-exit", label: "Discreet Exit Rescue" },
];

export function DiscoverCustomizer({
  remoteConfig,
  onSaveKey,
}: {
  remoteConfig: RemoteConfigRow[];
  onSaveKey: (key: string, enabled: boolean, valueText: string) => Promise<void>;
}) {
  const [slides, setSlides] = useState<HeroSlide[]>([]);
  const [sections, setSections] = useState<SectionConfig>({});
  const [overrides, setOverrides] = useState<FeatureOverride>({});
  const [selectedRoute, setSelectedRoute] = useState(KNOWN_FEATURES[0].route);
  const [saving, setSaving] = useState<string | null>(null);

  useEffect(() => {
    const heroRow = remoteConfig.find((r) => r.key === "discover_hero_slides");
    if (heroRow?.value_text) {
      try {
        const parsed = JSON.parse(heroRow.value_text);
        if (Array.isArray(parsed)) setSlides(parsed);
      } catch {}
    }
    const secRow = remoteConfig.find((r) => r.key === "discover_sections_config");
    if (secRow?.value_text) {
      try {
        const parsed = JSON.parse(secRow.value_text);
        if (parsed && typeof parsed === "object") setSections(parsed);
      } catch {}
    }
    const featRow = remoteConfig.find((r) => r.key === "discover_feature_overrides");
    if (featRow?.value_text) {
      try {
        const parsed = JSON.parse(featRow.value_text);
        if (parsed && typeof parsed === "object") setOverrides(parsed);
      } catch {}
    }
  }, [remoteConfig]);

  const saveHero = async () => {
    setSaving("hero");
    await onSaveKey("discover_hero_slides", true, JSON.stringify(slides));
    setSaving(null);
  };

  const saveSections = async () => {
    setSaving("sections");
    await onSaveKey("discover_sections_config", true, JSON.stringify(sections));
    setSaving(null);
  };

  const saveFeatures = async () => {
    setSaving("features");
    await onSaveKey("discover_feature_overrides", true, JSON.stringify(overrides));
    setSaving(null);
  };

  const currentFeat = overrides[selectedRoute] ?? { enabled: true };

  return (
    <div className="space-y-6">
      {/* 1. Hero Banner Slides Editor */}
      <div className="rounded-2xl border border-violet-500/20 bg-slate-900/60 p-5 space-y-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <ImageIcon className="h-4 w-4 text-amber-400" />
            <h3 className="text-sm font-bold text-white">Discover Hero Banner Slides (Image &amp; Text)</h3>
          </div>
          <div className="flex gap-2">
            <button
              onClick={() =>
                setSlides((prev) => [
                  ...prev,
                  {
                    badge: "FEATURED",
                    title1: "Explore something\n",
                    accent: "special.",
                    subtitle: "Curated experiences tailored for you.",
                    image: "assets/images/couple_welcome.webp",
                  },
                ])
              }
              className="flex items-center gap-1 px-3 py-1.5 rounded-xl bg-white/10 text-xs font-semibold text-white hover:bg-white/20"
            >
              <Plus className="h-3.5 w-3.5" /> Add Slide
            </button>
            <button
              onClick={saveHero}
              className="flex items-center gap-1 px-3 py-1.5 rounded-xl bg-violet-600 text-xs font-semibold text-white hover:bg-violet-500"
            >
              <Save className="h-3.5 w-3.5" /> {saving === "hero" ? "Saving..." : "Save Hero"}
            </button>
          </div>
        </div>

        <div className="grid md:grid-cols-3 gap-4">
          {slides.map((s, idx) => (
            <div key={idx} className="rounded-xl border border-white/10 bg-black/30 p-3 space-y-2 text-xs">
              <div className="flex items-center justify-between text-slate-400">
                <span className="font-semibold">Slide #{idx + 1}</span>
                {slides.length > 1 && (
                  <button
                    onClick={() => setSlides((prev) => prev.filter((_, i) => i !== idx))}
                    className="text-rose-400 hover:text-rose-300"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                  </button>
                )}
              </div>
              <input
                value={s.badge}
                onChange={(e) =>
                  setSlides((prev) => prev.map((x, i) => (i === idx ? { ...x, badge: e.target.value } : x)))
                }
                placeholder="Badge (e.g. FOR YOU)"
                className="w-full rounded-lg bg-white/5 px-2.5 py-1.5 text-white outline-none"
              />
              <input
                value={s.title1}
                onChange={(e) =>
                  setSlides((prev) => prev.map((x, i) => (i === idx ? { ...x, title1: e.target.value } : x)))
                }
                placeholder="Headline prefix"
                className="w-full rounded-lg bg-white/5 px-2.5 py-1.5 text-white outline-none"
              />
              <input
                value={s.accent}
                onChange={(e) =>
                  setSlides((prev) => prev.map((x, i) => (i === idx ? { ...x, accent: e.target.value } : x)))
                }
                placeholder="Accent word"
                className="w-full rounded-lg bg-white/5 px-2.5 py-1.5 text-white outline-none"
              />
              <input
                value={s.subtitle}
                onChange={(e) =>
                  setSlides((prev) => prev.map((x, i) => (i === idx ? { ...x, subtitle: e.target.value } : x)))
                }
                placeholder="Subtitle"
                className="w-full rounded-lg bg-white/5 px-2.5 py-1.5 text-white outline-none"
              />
              <input
                value={s.image}
                onChange={(e) =>
                  setSlides((prev) => prev.map((x, i) => (i === idx ? { ...x, image: e.target.value } : x)))
                }
                placeholder="Image URL (https://...) or asset path"
                className="w-full rounded-lg bg-white/5 px-2.5 py-1.5 text-cyan-300 outline-none"
              />
            </div>
          ))}
        </div>
      </div>

      {/* 2. Discover Sections Visibility & Titles */}
      <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-5 space-y-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <LayoutGrid className="h-4 w-4 text-cyan-400" />
            <h3 className="text-sm font-bold text-white">Discover Sections (Show/Hide &amp; Rename)</h3>
          </div>
          <button
            onClick={saveSections}
            className="flex items-center gap-1 px-3 py-1.5 rounded-xl bg-violet-600 text-xs font-semibold text-white hover:bg-violet-500"
          >
            <Save className="h-3.5 w-3.5" /> {saving === "sections" ? "Saving..." : "Save Sections"}
          </button>
        </div>

        <div className="grid md:grid-cols-3 gap-3">
          {Object.entries(sections).map(([key, cfg]) => (
            <div key={key} className="rounded-xl border border-white/10 bg-black/30 p-3 space-y-2 text-xs">
              <div className="flex items-center justify-between">
                <span className="text-slate-400 font-mono">{key}</span>
                <button
                  onClick={() =>
                    setSections((prev) => ({
                      ...prev,
                      [key]: { ...cfg, enabled: !cfg.enabled },
                    }))
                  }
                  className={`px-2 py-0.5 rounded-full font-bold ${
                    cfg.enabled ? "bg-emerald-500 text-slate-950" : "bg-slate-700 text-slate-300"
                  }`}
                >
                  {cfg.enabled ? "VISIBLE" : "HIDDEN"}
                </button>
              </div>
              <input
                value={cfg.title}
                onChange={(e) =>
                  setSections((prev) => ({
                    ...prev,
                    [key]: { ...cfg, title: e.target.value },
                  }))
                }
                className="w-full rounded-lg bg-white/5 px-2.5 py-1.5 text-white outline-none"
              />
            </div>
          ))}
        </div>
      </div>

      {/* 3. Feature Card Customizer */}
      <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-5 space-y-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Sparkles className="h-4 w-4 text-violet-400" />
            <h3 className="text-sm font-bold text-white">Discover Feature Cards Customizer</h3>
          </div>
          <button
            onClick={saveFeatures}
            className="flex items-center gap-1 px-3 py-1.5 rounded-xl bg-violet-600 text-xs font-semibold text-white hover:bg-violet-500"
          >
            <Save className="h-3.5 w-3.5" /> {saving === "features" ? "Saving..." : "Save Feature"}
          </button>
        </div>

        <div className="grid md:grid-cols-2 gap-4 text-xs">
          <select
            value={selectedRoute}
            onChange={(e) => setSelectedRoute(e.target.value)}
            className="rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
          >
            {KNOWN_FEATURES.map((f) => (
              <option key={f.route} value={f.route}>
                {f.label} ({f.route})
              </option>
            ))}
          </select>

          <button
            onClick={() =>
              setOverrides((prev) => ({
                ...prev,
                [selectedRoute]: { ...currentFeat, enabled: !currentFeat.enabled },
              }))
            }
            className={`rounded-xl px-3 py-2 font-bold ${
              currentFeat.enabled !== false
                ? "bg-emerald-500 text-slate-950"
                : "bg-rose-500/30 text-rose-200"
            }`}
          >
            {currentFeat.enabled !== false ? "Feature Enabled" : "Feature Hidden"}
          </button>

          <input
            value={currentFeat.title ?? ""}
            onChange={(e) =>
              setOverrides((prev) => ({
                ...prev,
                [selectedRoute]: { ...currentFeat, title: e.target.value },
              }))
            }
            placeholder="Custom card title (optional)"
            className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-white outline-none"
          />
          <input
            value={currentFeat.subtitle ?? ""}
            onChange={(e) =>
              setOverrides((prev) => ({
                ...prev,
                [selectedRoute]: { ...currentFeat, subtitle: e.target.value },
              }))
            }
            placeholder="Custom card subtitle (optional)"
            className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-white outline-none"
          />
          <input
            value={currentFeat.cta ?? ""}
            onChange={(e) =>
              setOverrides((prev) => ({
                ...prev,
                [selectedRoute]: { ...currentFeat, cta: e.target.value },
              }))
            }
            placeholder="Custom CTA button text (optional)"
            className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-white outline-none"
          />
          <input
            value={currentFeat.image ?? ""}
            onChange={(e) =>
              setOverrides((prev) => ({
                ...prev,
                [selectedRoute]: { ...currentFeat, image: e.target.value },
              }))
            }
            placeholder="Custom image URL https://... (optional)"
            className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-cyan-300 outline-none"
          />
        </div>
      </div>
    </div>
  );
}
