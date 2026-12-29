# BrainStorm — Supabase Setup

## 1. Create a Supabase project

Go to https://supabase.com → New project. Free tier is fine.

## 2. Run the schema

Dashboard → SQL Editor → New query → paste the full contents of `schema.sql` → Run.

This creates:
- `brainstorms` — one row per Grill Me session
- `nodes` — every node on the canvas
- `edges` — connections between nodes
- `question_bank` — the Grill Me questions (pre-seeded)

## 3. Add your keys to index.html

Find these two lines near the bottom of `index.html`:

```js
const SB_URL  = 'https://YOUR_PROJECT_ID.supabase.co';
const SB_ANON = 'YOUR_ANON_KEY';
```

Replace with your values from:
**Supabase Dashboard → Project Settings → API**

- **Project URL** → `SB_URL`
- **anon / public key** → `SB_ANON`

## 4. (Optional) Enable Auth

The schema has RLS policies that scope rows to `auth.uid()`.
Without Auth enabled, the anon key bypasses RLS (fine for local dev).
To add login: Supabase Dashboard → Authentication → Providers → enable Email.
Then wire `signUp` / `signIn` from `api.js` into your app.

## 5. Test it

Open `index.html`, complete the Grill Me flow, build your brain, then click **💾 Save**.
Check Supabase Dashboard → Table Editor → `brainstorms` — your row should appear.

## Files

| File | Purpose |
|------|---------|
| `schema.sql` | Full DB schema + seed data — run once |
| `api.js` | Reusable JS module for all DB operations |
| `README.md` | This file |

## api.js exports

| Function | What it does |
|----------|-------------|
| `createBrainstorm({title, answers})` | Save a new Grill Me result |
| `listBrainstorms()` | All brainstorms for current user |
| `loadBrainstorm(id)` | Storm + all nodes + edges |
| `renameBrainstorm(id, title)` | Rename |
| `deleteBrainstorm(id)` | Delete (cascades) |
| `saveNodes(stormId, nodes)` | Replace all nodes |
| `upsertNode(stormId, node)` | Live single-node save |
| `saveEdges(stormId, edges, idMap)` | Replace all edges |
| `saveBrainState(stormId, nodes, edges)` | Nodes + edges in one call |
| `loadQuestions()` | Fetch question bank for dynamic UI |
| `signUp(email, pw)` | Register user |
| `signIn(email, pw)` | Sign in, stores session |
| `signOut()` | Clear session |
