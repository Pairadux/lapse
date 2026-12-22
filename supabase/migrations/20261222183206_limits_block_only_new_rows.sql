-- Account limits block only new rows (ROADMAP P2-05).
--
-- The app upserts every change, and Postgres runs BEFORE INSERT triggers
-- before it knows the row already exists. So at a limit, edits, ratings and
-- deletes were refused as well, and the app had no way back under it.
--
-- A row that already exists now passes, and so does one that arrives deleted,
-- since deleted rows don't count. Bringing a deleted row back does count, so
-- that is checked on update; before, it could go over the limit. The update
-- trigger's name sorts after keep_newest_edit, so an older edit is still
-- skipped instead of being refused.
--
-- No limit, RLS policy or privilege changes.

BEGIN;

-- For decks and cards. Arguments: the limit and the primary key column.
CREATE OR REPLACE FUNCTION public.enforce_row_limit()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  max_rows  integer := (TG_ARGV[0])::integer;
  row_known boolean := false;
  row_count integer;
BEGIN
  IF NEW.is_deleted THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    EXECUTE format(
      'SELECT EXISTS (SELECT 1 FROM %I.%I t WHERE t.%I = ($1).%I)',
      TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_ARGV[1], TG_ARGV[1]
    ) INTO row_known USING NEW;
    IF row_known THEN
      RETURN NEW;
    END IF;
  END IF;

  EXECUTE format(
    'SELECT count(*) FROM %I.%I WHERE user_id = $1 AND NOT is_deleted',
    TG_TABLE_SCHEMA, TG_TABLE_NAME
  ) INTO row_count USING NEW.user_id;

  IF row_count >= max_rows THEN
    RAISE EXCEPTION 'Row limit exceeded: maximum % allowed per user', max_rows
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

-- For session summaries, which have no is_deleted. Same arguments.
CREATE OR REPLACE FUNCTION public.enforce_row_limit_total()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  max_rows  integer := (TG_ARGV[0])::integer;
  row_known boolean;
  row_count integer;
BEGIN
  EXECUTE format(
    'SELECT EXISTS (SELECT 1 FROM %I.%I t WHERE t.%I = ($1).%I)',
    TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_ARGV[1], TG_ARGV[1]
  ) INTO row_known USING NEW;
  IF row_known THEN
    RETURN NEW;
  END IF;

  EXECUTE format(
    'SELECT count(*) FROM %I.%I WHERE user_id = $1',
    TG_TABLE_SCHEMA, TG_TABLE_NAME
  ) INTO row_count USING NEW.user_id;

  IF row_count >= max_rows THEN
    RAISE EXCEPTION 'Row limit exceeded: maximum % allowed per user', max_rows
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER enforce_deck_limit ON public.decks;
DROP TRIGGER enforce_card_limit ON public.cards;
DROP TRIGGER enforce_session_summary_limit ON public.review_session_summary;

CREATE TRIGGER enforce_deck_limit BEFORE INSERT ON public.decks
  FOR EACH ROW EXECUTE FUNCTION public.enforce_row_limit('100', 'deck_id');
CREATE TRIGGER enforce_card_limit BEFORE INSERT ON public.cards
  FOR EACH ROW EXECUTE FUNCTION public.enforce_row_limit('10000', 'card_id');
CREATE TRIGGER enforce_session_summary_limit
  BEFORE INSERT ON public.review_session_summary
  FOR EACH ROW EXECUTE FUNCTION public.enforce_row_limit_total('5000', 'id');

CREATE TRIGGER limit_deck_undelete BEFORE UPDATE ON public.decks
  FOR EACH ROW WHEN (OLD.is_deleted AND NOT NEW.is_deleted)
  EXECUTE FUNCTION public.enforce_row_limit('100', 'deck_id');
CREATE TRIGGER limit_card_undelete BEFORE UPDATE ON public.cards
  FOR EACH ROW WHEN (OLD.is_deleted AND NOT NEW.is_deleted)
  EXECUTE FUNCTION public.enforce_row_limit('10000', 'card_id');

COMMIT;
