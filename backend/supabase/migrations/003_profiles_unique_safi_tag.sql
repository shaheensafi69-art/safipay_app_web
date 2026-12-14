-- ==============================================================================
-- SAFIPAY PROFILE UNIQUENESS ENFORCEMENT
-- Migration: 003_profiles_unique_safi_tag.sql
-- Ensures no two users can ever register or hold the same @safi_tag
-- ==============================================================================

CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_unique_safi_tag_lower
    ON public.profiles (LOWER(safi_tag))
    WHERE safi_tag IS NOT NULL;
