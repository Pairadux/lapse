-- Newest edit wins (ROADMAP P2-02).
--
-- Devices push before they pull, and set_updated_at accepted every update and
-- restamped it now(). So an older offline edit, sent late, replaced a newer one
-- from another device, and could bring back a card deleted there.
--
-- updated_at is now the time the edit was made, and an update older than the
-- stored row is skipped. The upsert still succeeds, so the rest of its page is
-- saved, and the pull that follows gives the sender the newer row. Equal times
-- are accepted, which keeps retries harmless.
--
-- Times come from the devices' clocks. One in the future is held to now(), so a
-- clock that runs ahead can't shut out the other device's edits. The insert
-- half also covers upserts: excluded.* carries what BEFORE INSERT triggers set.
--
-- No RLS policy or privilege changes.

BEGIN;

CREATE OR REPLACE FUNCTION public.keep_newest_edit()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  new.updated_at = least(new.updated_at, now());
  IF TG_OP = 'UPDATE' AND new.updated_at < old.updated_at THEN
    RETURN NULL; -- skips this row
  END IF;
  RETURN new;
END;
$$;

DROP TRIGGER handle_updated_at ON public.decks;
DROP TRIGGER handle_updated_at ON public.cards;
DROP TRIGGER handle_updated_at ON public.review_session_summary;
DROP FUNCTION public.set_updated_at();

CREATE TRIGGER keep_newest_edit BEFORE INSERT OR UPDATE ON public.decks
  FOR EACH ROW EXECUTE FUNCTION public.keep_newest_edit();
CREATE TRIGGER keep_newest_edit BEFORE INSERT OR UPDATE ON public.cards
  FOR EACH ROW EXECUTE FUNCTION public.keep_newest_edit();
CREATE TRIGGER keep_newest_edit BEFORE INSERT OR UPDATE ON public.review_session_summary
  FOR EACH ROW EXECUTE FUNCTION public.keep_newest_edit();

COMMIT;
