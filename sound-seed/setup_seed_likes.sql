-- ============================================
-- setup_seed_likes.sql
-- ============================================
-- Purpose: Create the seed_likes table to track user likes on seeds
-- This enables the dopamine feature where seed droppers see who liked their drops

BEGIN;

-- Create seed_likes table
CREATE TABLE IF NOT EXISTS public.seed_likes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  seed_id UUID NOT NULL REFERENCES public.seeds(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  
  -- Ensure each user can only like a seed once
  UNIQUE(user_id, seed_id)
);

-- Create indices for fast queries
CREATE INDEX IF NOT EXISTS seed_likes_user_id_idx ON public.seed_likes(user_id);
CREATE INDEX IF NOT EXISTS seed_likes_seed_id_idx ON public.seed_likes(seed_id);

-- Enable RLS (Row Level Security)
ALTER TABLE public.seed_likes ENABLE ROW LEVEL SECURITY;

-- RLS policies
-- Allow users to see all likes on any seed
CREATE POLICY "Anyone can view seed likes" ON public.seed_likes
  FOR SELECT USING (true);

-- Allow users to like seeds (insert their own like)
CREATE POLICY "Users can like seeds" ON public.seed_likes
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Allow users to unlike seeds (delete their own like)
CREATE POLICY "Users can unlike seeds" ON public.seed_likes
  FOR DELETE USING (auth.uid() = user_id);

COMMIT;
