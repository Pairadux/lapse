-- App versions up to 0.6.0 uploaded review ratings as 0-3 instead of 1-4 and
-- timestamps as local time without an offset. Every review and session
-- summary on the server is therefore wrong, and "Again" reviews (rating 0)
-- were rejected outright. Clients from 0.6.1 correct their local copies and
-- re-upload them, so the server copy is cleared rather than repaired.
--
-- Apply this BEFORE any 0.6.1 client syncs: a client that uploads first marks
-- its rows synced, and they would not be re-sent after the delete.
--
-- Raising min_app_version stops older clients from uploading bad rows again.

BEGIN;

DELETE FROM public.reviews;
DELETE FROM public.review_session_summary;

UPDATE public.app_config SET value = '0.6.1' WHERE key = 'min_app_version';

COMMIT;
