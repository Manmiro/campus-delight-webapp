-- Compatibility repair for a deployed RPC/view that still reads the
-- historical outlet-level 7-day loan rate.
--
-- The current application rules use a 15% charge for 7-day Pay Later loans.
-- Existing loans keep their stored charge; this only supplies the missing
-- outlet column required by the deployed database object.
ALTER TABLE public.outlets
  ADD COLUMN IF NOT EXISTS loan_rate_7d_pct integer NOT NULL DEFAULT 15;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'outlets_loan_rate_7d_pct_check'
      AND conrelid = 'public.outlets'::regclass
  ) THEN
    ALTER TABLE public.outlets
      ADD CONSTRAINT outlets_loan_rate_7d_pct_check
      CHECK (loan_rate_7d_pct >= 0 AND loan_rate_7d_pct <= 100);
  END IF;
END
$$;

-- Public/authenticated callers may read only the explicitly approved outlet
-- fields. Add this field without reopening the rest of the outlet record.
GRANT SELECT (loan_rate_7d_pct) ON public.outlets TO anon, authenticated;
