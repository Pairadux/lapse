-- Pull cursor fix (ROADMAP P1-03).
--
-- Clients pulled rows whose updated_at (reviews: reviewed_at) was newer than
-- their last cursor. Those values are set by the client on insert, so a row
-- created offline could carry a time older than another device's cursor and
-- never be pulled. server_updated_at is stamped by the server on every insert
-- and update (a client-sent value is overwritten) and is now the only pull
-- cursor. updated_at keeps its role in last-write-wins conflict resolution.
--
-- Existing rows get the migration time, so every device re-pulls everything
-- once. Merging pulled rows is idempotent, so that is harmless.
--
-- No RLS policy changes: the table-level grants already cover the new column.

BEGIN;

ALTER TABLE public.decks
  ADD COLUMN server_updated_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE public.cards
  ADD COLUMN server_updated_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE public.reviews
  ADD COLUMN server_updated_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE public.review_session_summary
  ADD COLUMN server_updated_at timestamptz NOT NULL DEFAULT now();

CREATE OR REPLACE FUNCTION public.set_server_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  new.server_updated_at = now();
  RETURN new;
END;
$$;

CREATE TRIGGER handle_server_updated_at BEFORE INSERT OR UPDATE ON public.decks
  FOR EACH ROW EXECUTE FUNCTION public.set_server_updated_at();
CREATE TRIGGER handle_server_updated_at BEFORE INSERT OR UPDATE ON public.cards
  FOR EACH ROW EXECUTE FUNCTION public.set_server_updated_at();
CREATE TRIGGER handle_server_updated_at BEFORE INSERT OR UPDATE ON public.reviews
  FOR EACH ROW EXECUTE FUNCTION public.set_server_updated_at();
CREATE TRIGGER handle_server_updated_at BEFORE INSERT OR UPDATE ON public.review_session_summary
  FOR EACH ROW EXECUTE FUNCTION public.set_server_updated_at();

-- Pulls filter on server_updated_at, alongside the user_id RLS check.
CREATE INDEX idx_decks_user_server_updated
  ON public.decks(user_id, server_updated_at);
CREATE INDEX idx_cards_user_server_updated
  ON public.cards(user_id, server_updated_at);
CREATE INDEX idx_reviews_user_server_updated
  ON public.reviews(user_id, server_updated_at);
CREATE INDEX idx_session_summary_user_server_updated
  ON public.review_session_summary(user_id, server_updated_at);

COMMIT;
