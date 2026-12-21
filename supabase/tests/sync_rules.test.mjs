// Checks the server's sync rules by running every migration on an embedded
// Postgres (PGlite). Run with `just test-db`; nothing remote is touched.

import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { before, test } from 'node:test';

const { PGlite } = await import(process.env.PGLITE);
const migrations = new URL('../migrations/', import.meta.url);
const user = '00000000-0000-0000-0000-000000000001';

const monday = '2026-12-07T10:00:00.000Z';
const tuesday = '2026-12-08T10:00:00.000Z';
const wednesday = '2026-12-09T10:00:00.000Z';

let db;
let lastId = 0;
const newId = () =>
  `10000000-0000-0000-0000-${String(++lastId).padStart(12, '0')}`;

before(async () => {
  db = new PGlite();
  // Stand-ins for what Supabase provides.
  await db.exec(`
    CREATE ROLE anon;
    CREATE ROLE authenticated;
    CREATE SCHEMA auth;
    CREATE TABLE auth.users (id uuid PRIMARY KEY);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS
      $$ SELECT nullif(current_setting('test.uid', true), '')::uuid $$;
    GRANT USAGE ON SCHEMA auth, public TO authenticated;
    CREATE SCHEMA realtime;
    CREATE TABLE realtime.messages (id int);
    CREATE FUNCTION realtime.topic() RETURNS text LANGUAGE sql AS
      $$ SELECT '' $$;
    CREATE FUNCTION realtime.send(jsonb, text, text, boolean)
      RETURNS void LANGUAGE sql AS $$ SELECT $$;
  `);
  for (const file of readdirSync(migrations).sort()) {
    if (file.endsWith('.sql')) {
      await db.exec(readFileSync(new URL(file, migrations), 'utf8'));
    }
  }
  await db.query('INSERT INTO auth.users VALUES ($1)', [user]);
  await db.exec(`SET test.uid = '${user}'; SET ROLE authenticated;`);
});

/** Upserts rows in one statement, as the app's push does through PostgREST. */
async function push(table, key, rows) {
  const columns = Object.keys(rows[0]);
  const updates = columns.map((c) => `${c} = excluded.${c}`).join(', ');
  await db.query(
    `INSERT INTO ${table} (${columns})
     SELECT ${columns} FROM json_populate_recordset(null::${table}, $1)
     ON CONFLICT (${key}) DO UPDATE SET ${updates}`,
    [JSON.stringify(rows)],
  );
}

const deckRow = (id, updatedAt, fields = {}) => ({
  deck_id: id,
  parent_id: null,
  deck_name: 'Deck',
  user_id: user,
  created_at: monday,
  updated_at: updatedAt,
  is_deleted: false,
  ...fields,
});

const cardRow = (id, deckId, updatedAt, fields = {}) => ({
  card_id: id,
  deck_id: deckId,
  front: 'front',
  back: 'back',
  user_id: user,
  created_at: monday,
  updated_at: updatedAt,
  due_date: monday,
  reps: 0,
  is_deleted: false,
  ...fields,
});

const pushDecks = (...rows) => push('decks', 'deck_id', rows);
const pushCards = (...rows) => push('cards', 'card_id', rows);

async function stored(table, key, id) {
  const { rows } = await db.query(`SELECT * FROM ${table} WHERE ${key} = $1`, [
    id,
  ]);
  return rows[0];
}
const card = (id) => stored('cards', 'card_id', id);
const deck = (id) => stored('decks', 'deck_id', id);

async function newDeck() {
  const id = newId();
  await pushDecks(deckRow(id, monday));
  return id;
}

test('an older edit sent later does not replace a newer one', async () => {
  const deckId = await newDeck();
  const id = newId();
  await pushCards(cardRow(id, deckId, monday));
  await pushCards(cardRow(id, deckId, wednesday, { reps: 7 }));
  const before = await card(id);

  await pushCards(cardRow(id, deckId, tuesday, { reps: 6 }));

  assert.deepEqual(await card(id), before);
});

test('a newer edit is saved with the time it was made', async () => {
  const deckId = await newDeck();
  const id = newId();
  await pushCards(cardRow(id, deckId, monday));
  const before = await card(id);

  await pushCards(cardRow(id, deckId, tuesday, { reps: 1 }));

  const after = await card(id);
  assert.equal(after.reps, 1);
  assert.equal(after.updated_at.toISOString(), tuesday);
  assert.ok(after.server_updated_at > before.server_updated_at);
});

test('sending the same edit again is accepted', async () => {
  const deckId = await newDeck();
  const id = newId();
  await pushCards(cardRow(id, deckId, monday));
  await pushCards(cardRow(id, deckId, monday, { front: 'resent' }));
  assert.equal((await card(id)).front, 'resent');
});

test('a deleted card stays deleted unless it was edited later', async () => {
  const deckId = await newDeck();
  const id = newId();
  await pushCards(cardRow(id, deckId, monday));
  await pushCards(cardRow(id, deckId, tuesday, { is_deleted: true }));

  await pushCards(cardRow(id, deckId, monday, { reps: 1 }));
  assert.equal((await card(id)).is_deleted, true);

  await pushCards(cardRow(id, deckId, wednesday, { reps: 1 }));
  assert.equal((await card(id)).is_deleted, false);
});

test('one older row does not hold back the rest of its page', async () => {
  const deckId = await newDeck();
  const stale = newId();
  const fresh = newId();
  await pushCards(cardRow(stale, deckId, wednesday, { reps: 7 }));

  await pushCards(
    cardRow(stale, deckId, tuesday, { reps: 6 }),
    cardRow(fresh, deckId, tuesday, { reps: 1 }),
  );

  assert.equal((await card(stale)).reps, 7);
  assert.equal((await card(fresh)).reps, 1);
});

test('decks and session summaries follow the same rule', async () => {
  const deckId = newId();
  await pushDecks(deckRow(deckId, wednesday, { deck_name: 'New name' }));
  await pushDecks(deckRow(deckId, tuesday, { deck_name: 'Old name' }));
  assert.equal((await deck(deckId)).deck_name, 'New name');

  const id = newId();
  const summary = (updatedAt, total) => ({
    id,
    user_id: user,
    date: '2026-12-07',
    started_at: monday,
    ended_at: monday,
    total_reviews: total,
    updated_at: updatedAt,
  });
  await push('review_session_summary', 'id', [summary(wednesday, 9)]);
  await push('review_session_summary', 'id', [summary(tuesday, 1)]);
  const row = await stored('review_session_summary', 'id', id);
  assert.equal(row.total_reviews, 9);
});

test('a clock that runs ahead is held to the server time', async () => {
  const deckId = await newDeck();
  const id = newId();
  const future = '2100-01-01T00:00:00.000Z';

  await pushCards(cardRow(id, deckId, future));
  assert.ok((await card(id)).updated_at <= new Date(), 'on insert');

  await pushCards(cardRow(id, deckId, future, { reps: 1 }));
  assert.ok((await card(id)).updated_at <= new Date(), 'on update');
  assert.equal((await card(id)).reps, 1);

  // An edit made a moment later on the other device isn't shut out.
  await new Promise((done) => setTimeout(done, 20));
  const now = new Date().toISOString();
  await pushCards(cardRow(id, deckId, now, { reps: 2 }));
  assert.equal((await card(id)).reps, 2);
});
