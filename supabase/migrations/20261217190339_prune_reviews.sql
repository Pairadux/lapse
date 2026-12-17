-- Review cap (ROADMAP P1-04b).
--
-- enforce_review_limit refused any review past 10,000 per user, which would
-- eventually stop review sync for good. Instead, after each insert, delete the
-- inserting account's oldest reviews beyond the newest 10,000 (by reviewed_at).
-- Devices trim themselves to the same count (ReviewRepository.keepNewest).
--
-- SECURITY DEFINER: clients have no DELETE privilege or policy on reviews, so
-- the trigger must run as its owner. It only touches accounts whose rows were
-- just inserted, and those rows already passed the insert policy
-- (user_id = auth.uid()), so an account can only prune its own reviews.
-- search_path is empty and every name is schema-qualified.

BEGIN;

DROP TRIGGER enforce_review_limit ON public.reviews;

CREATE OR REPLACE FUNCTION public.prune_reviews()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  account uuid;
BEGIN
  FOR account IN SELECT DISTINCT user_id FROM inserted LOOP
    DELETE FROM public.reviews
     WHERE review_id IN (
       SELECT review_id
         FROM public.reviews
        WHERE user_id = account
        ORDER BY reviewed_at DESC, review_id DESC
       OFFSET 10000
     );
  END LOOP;
  RETURN NULL;
END;
$$;

-- Statement-level, so an upload page of up to 1,000 rows prunes once.
CREATE TRIGGER prune_reviews_after_insert
  AFTER INSERT ON public.reviews
  REFERENCING NEW TABLE AS inserted
  FOR EACH STATEMENT EXECUTE FUNCTION public.prune_reviews();

COMMIT;
