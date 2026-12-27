-- Delete all study data for an account (ROADMAP P2-08).
--
-- "Delete all study data" only cleared the device, so the next sync brought
-- everything back. delete_all_study_data() clears the caller's account in one
-- transaction.
--
-- Reviews and session summaries are deleted. Decks and cards stay as deleted
-- rows without their text, because other devices learn of a deletion only from
-- such rows. CHECK constraints refuse empty text, hence the placeholder. Rows
-- that were already deleted are included: their text goes too, and their new
-- time keeps an older offline edit from bringing them back (keep_newest_edit).
--
-- SECURITY INVOKER: RLS still guards every row, so accounts get two narrow new
-- rights, to delete their own reviews and their own session summaries. Both
-- policies filter on user_id, which is indexed in both tables.
--
-- Sync notifications now go out once per statement instead of once per row.
-- Clearing a full account would have sent over 15,000 at once, and Realtime
-- disconnects clients above 100 a second (Free plan). A statement-level trigger
-- sees no row, so the account comes from auth.uid(); RLS already limits every
-- write to that account's rows. Changes made outside the API (dashboard,
-- migrations) have no auth.uid() and no longer notify devices, which get them
-- with their next sync.

BEGIN;

-- Deleting reviews and session summaries

CREATE POLICY "Users can delete their own reviews"
  ON public.reviews FOR DELETE TO authenticated
  USING ((select auth.uid()) = user_id);

CREATE POLICY "Users can delete their own session summaries"
  ON public.review_session_summary FOR DELETE TO authenticated
  USING ((select auth.uid()) = user_id);

GRANT DELETE ON TABLE public.reviews TO authenticated;
GRANT DELETE ON TABLE public.review_session_summary TO authenticated;

CREATE FUNCTION public.delete_all_study_data()
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  account uuid := (select auth.uid());
BEGIN
  DELETE FROM public.reviews WHERE user_id = account;
  DELETE FROM public.review_session_summary WHERE user_id = account;

  UPDATE public.cards
     SET is_deleted = true, front = '-', back = '-', updated_at = now()
   WHERE user_id = account;
  UPDATE public.decks
     SET is_deleted = true, deck_name = '-', updated_at = now()
   WHERE user_id = account;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_all_study_data() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.delete_all_study_data() TO authenticated;

-- One sync notification per statement

CREATE OR REPLACE FUNCTION public.broadcast_sync_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  account uuid := (select auth.uid());
BEGIN
  IF account IS NOT NULL THEN
    PERFORM realtime.send(
      jsonb_build_object('table', TG_TABLE_NAME, 'op', TG_OP),
      'sync_change',
      'user:' || account::text || ':sync',
      true  -- private channel
    );
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER trg_decks_sync_broadcast ON public.decks;
DROP TRIGGER trg_cards_sync_broadcast ON public.cards;
DROP TRIGGER trg_reviews_sync_broadcast ON public.reviews;
DROP TRIGGER trg_summaries_sync_broadcast ON public.review_session_summary;

CREATE TRIGGER trg_decks_sync_broadcast
  AFTER INSERT OR UPDATE OR DELETE ON public.decks
  FOR EACH STATEMENT EXECUTE FUNCTION public.broadcast_sync_change();
CREATE TRIGGER trg_cards_sync_broadcast
  AFTER INSERT OR UPDATE OR DELETE ON public.cards
  FOR EACH STATEMENT EXECUTE FUNCTION public.broadcast_sync_change();
CREATE TRIGGER trg_reviews_sync_broadcast
  AFTER INSERT ON public.reviews
  FOR EACH STATEMENT EXECUTE FUNCTION public.broadcast_sync_change();
CREATE TRIGGER trg_summaries_sync_broadcast
  AFTER INSERT OR UPDATE OR DELETE ON public.review_session_summary
  FOR EACH STATEMENT EXECUTE FUNCTION public.broadcast_sync_change();

COMMIT;
