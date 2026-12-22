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

/** Runs [check] with a fresh account that has [count] decks, 100 by default. */
async function withFullAccount(check, count = 100) {
  const owner = newId();
  await db.exec('RESET ROLE');
  await db.query('INSERT INTO auth.users VALUES ($1)', [owner]);
  await db.exec(`SET test.uid = '${owner}'; SET ROLE authenticated;`);
  try {
    const row = (id, updatedAt, fields = {}) =>
      deckRow(id, updatedAt, { user_id: owner, ...fields });
    const ids = Array.from({ length: count }, newId);
    await pushDecks(...ids.map((id) => row(id, monday)));
    await check(ids, row, owner);
  } finally {
    await db.exec(`SET test.uid = '${user}'`);
  }
}
const overLimit = /Row limit exceeded: maximum 100/;

test('a full account can still edit and delete, but not add', async () => {
  await withFullAccount(async ([first, second, third], row) => {
    await pushDecks(row(first, tuesday, { deck_name: 'Renamed' }));
    assert.equal((await deck(first)).deck_name, 'Renamed');

    await assert.rejects(pushDecks(row(newId(), tuesday)), overLimit);

    // Deleting makes room for exactly one more.
    await pushDecks(row(second, tuesday, { is_deleted: true }));
    await pushDecks(row(newId(), tuesday));
    await assert.rejects(pushDecks(row(newId(), tuesday)), overLimit);

    // An edit and a new deck in one page: the page is refused as a whole.
    await assert.rejects(
      pushDecks(row(third, tuesday, { deck_name: 'No' }), row(newId(), tuesday)),
      overLimit,
    );
    assert.equal((await deck(third)).deck_name, 'Deck');
  });
});

test('the limit counts rows added earlier in the same page', async () => {
  await withFullAccount(async (_, row) => {
    await assert.rejects(
      pushDecks(row(newId(), tuesday), row(newId(), tuesday)),
      overLimit,
    );
    await pushDecks(row(newId(), tuesday));
  }, 99);
});

test('a row that arrives already deleted needs no room', async () => {
  await withFullAccount(async (_, row) => {
    const id = newId();
    await pushDecks(row(id, tuesday, { is_deleted: true }));
    assert.equal((await deck(id)).is_deleted, true);
  });
});

test('bringing back a deleted row counts as adding one', async () => {
  await withFullAccount(async ([first], row) => {
    await pushDecks(row(first, tuesday, { is_deleted: true }));
    await pushDecks(row(newId(), tuesday));

    await assert.rejects(pushDecks(row(first, wednesday)), overLimit);
    assert.equal((await deck(first)).is_deleted, true);

    // An older edit is skipped as usual, not refused.
    await pushDecks(row(first, monday));
    assert.equal((await deck(first)).is_deleted, true);
  });
});

test('a full account can still rate its cards', async () => {
  await withFullAccount(async ([deckId], _, owner) => {
    // Filled directly: pushing 10,000 rows counts them once per row.
    await db.exec('RESET ROLE; ALTER TABLE cards DISABLE TRIGGER USER;');
    await db.query(
      `INSERT INTO cards
         (card_id, deck_id, front, back, user_id, created_at, updated_at, due_date)
       SELECT ('20000000-0000-0000-0000-' || lpad(i::text, 12, '0'))::uuid,
         $1, 'front', 'back', $2, $3, $3, $3
       FROM generate_series(1, 10000) i`,
      [deckId, owner, monday],
    );
    await db.exec(
      'ALTER TABLE cards ENABLE TRIGGER USER; SET ROLE authenticated;',
    );
    const rated = '20000000-0000-0000-0000-000000000001';
    const row = (id, fields) =>
      cardRow(id, deckId, tuesday, { user_id: owner, ...fields });

    await pushCards(row(rated, { reps: 1 }));
    assert.equal((await card(rated)).reps, 1);
    await assert.rejects(pushCards(row(newId())), /maximum 10000/);
  });
});

test('a full history of study sessions can still be corrected', async () => {
  const owner = newId();
  await db.exec('RESET ROLE');
  await db.query('INSERT INTO auth.users VALUES ($1)', [owner]);
  await db.exec('ALTER TABLE review_session_summary DISABLE TRIGGER USER');
  await db.query(
    `INSERT INTO review_session_summary
       (id, user_id, date, started_at, ended_at, total_reviews, updated_at)
     SELECT ('30000000-0000-0000-0000-' || lpad(i::text, 12, '0'))::uuid,
       $1, '2026-12-07', $2, $2, 1, $2
     FROM generate_series(1, 5000) i`,
    [owner, monday],
  );
  await db.exec(`ALTER TABLE review_session_summary ENABLE TRIGGER USER;
    SET test.uid = '${owner}'; SET ROLE authenticated;`);
  const summary = (id) => ({
    id,
    user_id: owner,
    date: '2026-12-07',
    started_at: monday,
    ended_at: monday,
    total_reviews: 2,
    updated_at: tuesday,
  });
  const known = '30000000-0000-0000-0000-000000000001';
  await push('review_session_summary', 'id', [summary(known)]);
  const row = await stored('review_session_summary', 'id', known);
  assert.equal(row.total_reviews, 2);
  await assert.rejects(
    push('review_session_summary', 'id', [summary(newId())]),
    /maximum 5000/,
  );
  await db.exec(`SET test.uid = '${user}'`);
});
