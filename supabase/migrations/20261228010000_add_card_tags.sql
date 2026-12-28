-- Tags on cards (ROADMAP P2-21).
--
-- A card's tags are a JSON list stored as text, the same on the server as in
-- the app's own database, since the server never looks inside. Builds that
-- don't know the column leave it out of their upserts, which keeps the stored
-- tags, and drop it from what they pull.
--
-- The app allows 10 tags of 60 characters. The limit here leaves room for JSON
-- escapes and for raising that later, like the limit on a card's text.
--
-- "Delete all study data" blanks what a deleted card says, so it now clears
-- the tags too.
--
-- No RLS policy or privilege changes: both cover whole rows of the table.

BEGIN;

ALTER TABLE public.cards
  ADD COLUMN tags text NOT NULL DEFAULT '[]',
  ADD CONSTRAINT chk_tags_list CHECK (tags LIKE '[%]'),
  ADD CONSTRAINT chk_tags_length CHECK (length(tags) <= 2000);

CREATE OR REPLACE FUNCTION public.delete_all_study_data()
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
     SET is_deleted = true, front = '-', back = '-', tags = '[]',
         updated_at = now()
   WHERE user_id = account;
  UPDATE public.decks
     SET is_deleted = true, deck_name = '-', updated_at = now()
   WHERE user_id = account;
END;
$$;

COMMIT;
