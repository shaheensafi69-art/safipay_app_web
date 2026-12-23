ALTER TABLE IF EXISTS public.kyc_verifications
  ADD COLUMN IF NOT EXISTS liveness_video_url TEXT;

ALTER TABLE IF EXISTS public.kyc_submissions
  ADD COLUMN IF NOT EXISTS liveness_video_url TEXT;
