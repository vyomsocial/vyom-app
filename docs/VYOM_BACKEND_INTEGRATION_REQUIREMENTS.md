# VYOM — Backend Integration Requirements & API Contracts

**Product:** VYOM — AI-Powered Dating & Compatibility App  
**Primary BaaS:** Supabase (`https://rfqfydxhdubkdyzisgih.supabase.co`)  
**Auth Provider:** Supabase Auth + Google Identity Services  
**Database:** PostgreSQL with Row Level Security (RLS)

---

## 1. Authentication Layer (Live)

The app is integrated with Supabase Authentication:
- **Client Configuration:**
  - `SUPABASE_URL`: `https://rfqfydxhdubkdyzisgih.supabase.co`
  - `SUPABASE_ANON_KEY`: `eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...`
  - Deep Link Callback Schemes: `com.connect.vyom://login-callback` & `io.supabase.vyom://login-callback`
- **Supported Methods:**
  - Native Google OAuth (via Google Sign-In SDK + Supabase `signInWithIdToken`)
  - Email & Password with auto-confirm enabled on project configuration.

---

## 2. Recommended Database Schema & Tables

### A. Users & Profiles (`public.profiles`)
```sql
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    first_name TEXT NOT NULL,
    age INT,
    gender TEXT,
    bio TEXT,
    profession TEXT,
    company TEXT,
    city TEXT,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    avatar_urls TEXT[] DEFAULT '{}',
    archetype TEXT,
    attachment_style TEXT,
    love_languages JSONB DEFAULT '{}',
    is_incognito BOOLEAN DEFAULT false,
    is_verified BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public profiles are viewable by authenticated users." 
    ON public.profiles FOR SELECT USING (auth.role() = 'authenticated' AND NOT is_incognito);
CREATE POLICY "Users can update their own profile." 
    ON public.profiles FOR UPDATE USING (auth.uid() = id);
```

### B. SoulMatch Scores & Synastry (`public.match_scores`)
```sql
CREATE TABLE public.match_scores (
    user_a UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    user_b UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    overall_score INT NOT NULL,
    values_score INT,
    lifestyle_score INT,
    communication_score INT,
    intellectual_score INT,
    ai_synopsis TEXT,
    radar_attributes JSONB,
    PRIMARY KEY (user_a, user_b)
);
```

### C. Swipes, Mutual Connections & Secret Crushes (`public.connections`)
```sql
CREATE TABLE public.connections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sender_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    receiver_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    action TEXT CHECK (action IN ('like', 'pass', 'spark', 'secret_crush')),
    prompt_answer TEXT,
    is_mutual BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (sender_id, receiver_id)
);
```

### D. SafeDate Companion Check-Ins (`public.safety_checkins`)
```sql
CREATE TABLE public.safety_checkins (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    status TEXT CHECK (status IN ('active', 'completed', 'alert_triggered')),
    checkin_interval_minutes INT DEFAULT 60,
    emergency_contacts JSONB DEFAULT '[]',
    last_checkin TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW()
);
```

---

## 3. External API Integrations (Production Wiring)

1. **WebRTC Video Calling (`/chat/video-call`):**
   - Connect Agora RTC SDK or Twilio Video with token exchange endpoint: `POST /api/v1/video/token`.
2. **AI Wingman & Profile Optimizer (`/chat/ai-assistant`, `/chat/ai-optimizer`):**
   - Connect Supabase Edge Function to Google Gemini 1.5 Flash via REST endpoint: `POST /functions/v1/ai-wingman`.
3. **In-App Purchases & Subscriptions (`/subscription/tiers`):**
   - Connect `purchases_flutter` (RevenueCat) for Google Play Billing validation.
