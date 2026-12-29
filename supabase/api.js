/**
 * BrainStorm — Supabase API layer
 * Drop this file into your project and import it in index.html via:
 *   <script type="module" src="./supabase/api.js"></script>
 *
 * Replace SUPABASE_URL and SUPABASE_ANON_KEY with your project's values.
 * Find them at: Supabase Dashboard → Project Settings → API
 */

const SUPABASE_URL  = 'https://YOUR_PROJECT_ID.supabase.co';
const SUPABASE_ANON_KEY = 'YOUR_ANON_KEY';

// ── Tiny fetch wrapper (no SDK needed) ────────────────────────────────────

async function sbFetch(path, options = {}) {
  const url = `${SUPABASE_URL}/rest/v1/${path}`;
  const headers = {
    'apikey': SUPABASE_ANON_KEY,
    'Authorization': `Bearer ${getToken()}`,
    'Content-Type': 'application/json',
    'Prefer': 'return=representation',
    ...options.headers,
  };
  const res = await fetch(url, { ...options, headers });
  if (!res.ok) {
    const err = await res.text();
    throw new Error(`Supabase ${res.status}: ${err}`);
  }
  return res.status === 204 ? null : res.json();
}

function getToken() {
  // If you use Supabase Auth, swap this for the session access_token.
  // For anonymous/anon key access (dev mode), just return the anon key.
  try {
    const session = JSON.parse(localStorage.getItem('sb-session') || 'null');
    return session?.access_token ?? SUPABASE_ANON_KEY;
  } catch {
    return SUPABASE_ANON_KEY;
  }
}

// ── Auth helpers ──────────────────────────────────────────────────────────

export async function signUp(email, password) {
  const res = await fetch(`${SUPABASE_URL}/auth/v1/signup`, {
    method: 'POST',
    headers: { apikey: SUPABASE_ANON_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  const data = await res.json();
  if (data.access_token) localStorage.setItem('sb-session', JSON.stringify(data));
  return data;
}

export async function signIn(email, password) {
  const res = await fetch(`${SUPABASE_URL}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: SUPABASE_ANON_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  const data = await res.json();
  if (data.access_token) localStorage.setItem('sb-session', JSON.stringify(data));
  return data;
}

export function signOut() {
  localStorage.removeItem('sb-session');
}

export function currentUserId() {
  try {
    const s = JSON.parse(localStorage.getItem('sb-session') || 'null');
    return s?.user?.id ?? null;
  } catch { return null; }
}

// ── Brainstorms ───────────────────────────────────────────────────────────

/**
 * Save a completed Grill Me session as a new brainstorm.
 * Returns the created brainstorm row (with its id).
 */
export async function createBrainstorm({ title, answers }) {
  const uid = currentUserId();
  const rows = await sbFetch('brainstorms', {
    method: 'POST',
    body: JSON.stringify({ title, answers, user_id: uid }),
  });
  return rows[0];
}

/**
 * Load all brainstorms for the signed-in user.
 */
export async function listBrainstorms() {
  return sbFetch('brainstorms?select=id,title,answers,created_at&order=created_at.desc');
}

/**
 * Load a single brainstorm with all its nodes and edges.
 */
export async function loadBrainstorm(stormId) {
  const [storm, nodes, edges] = await Promise.all([
    sbFetch(`brainstorms?id=eq.${stormId}&select=*`),
    sbFetch(`nodes?storm_id=eq.${stormId}&select=*`),
    sbFetch(`edges?storm_id=eq.${stormId}&select=*`),
  ]);
  return { storm: storm[0], nodes, edges };
}

/**
 * Update a brainstorm's title.
 */
export async function renameBrainstorm(stormId, title) {
  return sbFetch(`brainstorms?id=eq.${stormId}`, {
    method: 'PATCH',
    body: JSON.stringify({ title }),
  });
}

/**
 * Delete a brainstorm (cascades to nodes + edges via FK).
 */
export async function deleteBrainstorm(stormId) {
  return sbFetch(`brainstorms?id=eq.${stormId}`, { method: 'DELETE' });
}

// ── Nodes ─────────────────────────────────────────────────────────────────

/**
 * Persist the entire node list for a brainstorm.
 * Deletes all old nodes first (upsert-by-replace pattern).
 * Returns the newly inserted rows.
 */
export async function saveNodes(stormId, nodes) {
  // Delete existing
  await sbFetch(`nodes?storm_id=eq.${stormId}`, { method: 'DELETE' });
  if (!nodes.length) return [];
  const rows = nodes.map(n => ({
    id:        n.dbId ?? undefined,   // keep existing DB id if we have it
    storm_id:  stormId,
    parent_id: n.parentDbId ?? null,
    label:     n.label,
    sublabel:  n.sublabel ?? null,
    type:      n.type,
    x:         n.x,
    y:         n.y,
    radius:    n.r,
    data:      n.data ?? {},
  }));
  return sbFetch('nodes', { method: 'POST', body: JSON.stringify(rows) });
}

/**
 * Upsert a single node (for live edits without a full save).
 */
export async function upsertNode(stormId, node) {
  const row = {
    storm_id: stormId,
    label:    node.label,
    sublabel: node.sublabel ?? null,
    type:     node.type,
    x:        node.x,
    y:        node.y,
    radius:   node.r,
    data:     node.data ?? {},
  };
  if (node.dbId) row.id = node.dbId;
  const rows = await sbFetch('nodes', {
    method: 'POST',
    headers: { Prefer: 'resolution=merge-duplicates,return=representation' },
    body: JSON.stringify(row),
  });
  return rows[0];
}

/**
 * Delete a single node (and its edges via cascade).
 */
export async function deleteNode(nodeDbId) {
  return sbFetch(`nodes?id=eq.${nodeDbId}`, { method: 'DELETE' });
}

// ── Edges ─────────────────────────────────────────────────────────────────

/**
 * Persist all edges for a brainstorm (replace pattern, same as nodes).
 * nodeIdMap: canvas node.id → DB node.id  (returned by saveNodes)
 */
export async function saveEdges(stormId, edges, nodeIdMap) {
  await sbFetch(`edges?storm_id=eq.${stormId}`, { method: 'DELETE' });
  if (!edges.length) return [];
  const rows = edges
    .map(e => ({
      storm_id:  stormId,
      from_node: nodeIdMap[e.from],
      to_node:   nodeIdMap[e.to],
      strength:  e.strength ?? 0.04,
      dashed:    e.dashed ?? false,
    }))
    .filter(r => r.from_node && r.to_node);  // skip if mapping missing
  if (!rows.length) return [];
  return sbFetch('edges', { method: 'POST', body: JSON.stringify(rows) });
}

// ── Full save (nodes + edges in one call) ─────────────────────────────────

/**
 * saveBrainState(stormId, nodes, edges)
 * Convenience: saves nodes first, builds the id map, then saves edges.
 * Returns { nodes: [...], edges: [...] }
 */
export async function saveBrainState(stormId, nodes, edges) {
  const savedNodes = await saveNodes(stormId, nodes);

  // Build canvas-id → db-id map using label+type as a heuristic match
  // (canvas nodes have no db id until they're saved)
  const nodeIdMap = {};
  nodes.forEach((n, i) => {
    if (savedNodes[i]) nodeIdMap[n.id] = savedNodes[i].id;
  });

  const savedEdges = await saveEdges(stormId, edges, nodeIdMap);
  return { nodes: savedNodes, edges: savedEdges };
}

// ── Question bank ─────────────────────────────────────────────────────────

/**
 * Load all active questions, ordered by step + sort_order.
 * Use this to drive the Grill Me UI dynamically instead of hardcoded HTML.
 */
export async function loadQuestions() {
  return sbFetch('question_bank?active=eq.true&order=step.asc,sort_order.asc&select=*');
}
