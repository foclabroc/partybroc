// Page /admin de PartyBroc. Tout le texte passe par des nœuds texte (jamais de HTML construit à la main).
'use strict';

const $app = document.getElementById('app');
const $toast = document.getElementById('toast');

function h(tag, attrs, ...kids) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs || {})) {
    if (v == null || v === false) continue;
    if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (k === 'value' || k === 'checked' || k === 'disabled') e[k] = v;
    else if (k === 'width') e.style.width = v;
    else e.setAttribute(k, v === true ? '' : v);
  }
  e.append(...kids.flat(3).filter((x) => x != null && x !== false).map((x) => (x instanceof Node ? x : String(x))));
  return e;
}

let toastTimer;
function toast(msg, bad) {
  $toast.textContent = msg;
  $toast.className = bad ? 'on bad' : 'on';
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { $toast.className = ''; }, bad ? 6000 : 2600);
}

async function call(name, body) {
  let r, data;
  try {
    r = await fetch(`/admin/api/${name}`, { method: 'POST', headers: { 'content-type': 'application/json', 'x-pb-admin': '1' }, body: JSON.stringify(body || {}) });
    data = await r.json();
  } catch { throw new Error('Le serveur ne répond pas'); }
  if (!data.ok) {
    if (r.status === 401 && name !== 'login') { stop(); start(); }
    throw new Error(data.msg || 'Erreur');
  }
  return data;
}
// Action d'un bouton : message d'erreur à l'écran, bouton bloqué pendant l'envoi
const act = (fn) => async (ev) => {
  const b = ev?.currentTarget;
  if (b) b.disabled = true;
  try { await fn(ev); } catch (e) { toast(e.message, true); } finally { if (b) b.disabled = false; }
};

const nf = new Intl.NumberFormat('fr-FR');
const n = (v) => nf.format(Math.round(v || 0));
const pl = (v, one, many) => `${n(v)} ${v > 1 ? many || one + 's' : one}`;
const when = (d) => (d ? new Date(d).toLocaleString('fr-FR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }) : 'jamais');
function dur(sec) {
  const m = Math.round(sec / 60);
  if (sec < 60) return `${Math.round(sec)} s`;
  if (m < 60) return `${m} min`;
  if (m < 2880) return `${Math.floor(m / 60)} h ${String(m % 60).padStart(2, '0')}`;
  return `${Math.floor(m / 1440)} jours`;
}

// ------------------------------------------------------------ fenêtres
function dialog(title, body, { ok = 'Enregistrer', danger = false, onOk } = {}) {
  const err = h('p', { class: 'err', role: 'alert', hidden: true });
  const okBtn = h('button', { class: `btn ${danger ? 'danger' : 'main'}`, type: 'submit' }, ok);
  const d = h('dialog', { 'aria-label': title }, h('form', {
    onsubmit: async (ev) => {
      ev.preventDefault();
      okBtn.disabled = true; err.hidden = true;
      try { if ((await onOk?.()) !== false) d.close(); } catch (e) { err.textContent = e.message; err.hidden = false; } finally { okBtn.disabled = false; }
    },
  }, h('h2', {}, title), body, err,
  h('div', { class: 'row' }, okBtn, h('button', { class: 'btn', type: 'button', onclick: () => d.close() }, onOk ? 'Annuler' : 'Fermer'))));
  if (!onOk) okBtn.remove();
  d.addEventListener('close', () => d.remove());
  document.body.append(d);
  d.showModal();
  return d;
}
const confirmBox = (title, text, ok, onOk) => dialog(title, h('p', {}, text), { ok, danger: true, onOk });
const field = (label, input, wide) => h('label', { class: `f${wide ? ' wide' : ''}` }, label, input);

// ------------------------------------------------------------ connexion
async function start() {
  let s;
  try { s = await call('hello'); } catch (e) { $app.replaceChildren(h('div', { class: 'login' }, h('p', {}, e.message))); return; }
  if (s.logged) return shell();
  const box = (title, ...x) => $app.replaceChildren(h('div', { class: 'login' }, h('div', { class: 'card' }, h('h1', {}, title), ...x)));
  if (s.setup && !s.self) {
    return box('Première ouverture', h('p', {}, `Le mot de passe se choisit sur le PC du serveur. Ouvre cette adresse sur ce PC :`), h('p', {}, h('b', {}, 'http://localhost:4100/admin')));
  }
  const pw = h('input', { type: 'password', autocomplete: s.setup ? 'new-password' : 'current-password', required: true });
  const pw2 = s.setup && h('input', { type: 'password', autocomplete: 'new-password', required: true });
  const err = h('p', { class: 'err', role: 'alert' });
  const go = h('button', { class: 'btn main' }, s.setup ? 'Créer le mot de passe' : 'Entrer');
  box(s.setup ? 'Choisis un mot de passe' : 'PartyBroc', h('form', {
    class: 'stack', onsubmit: async (ev) => {
      ev.preventDefault();
      err.textContent = '';
      if (pw2 && pw.value !== pw2.value) { err.textContent = 'Les deux mots de passe sont différents'; return; }
      go.disabled = true;
      try { await call(s.setup ? 'setup' : 'login', { password: pw.value }); shell(); } catch (e) { err.textContent = e.message; pw.select(); } finally { go.disabled = false; }
    },
  }, s.setup && h('p', { class: 'muted' }, 'Il protège cette page. 8 caractères minimum.'),
    field('Mot de passe', pw), pw2 && field('Encore une fois', pw2), err, go));
  pw.focus();
}

// ------------------------------------------------------------ cadre
const TABS = { home: ['🏠', 'Accueil', home], players: ['👥', 'Joueurs', playersPage], content: ['❓', 'Questions', contentPage], perms: ['🔑', 'Salons permanents', perms], stats: ['📊', 'Statistiques', stats], games: ['🎲', 'Jeux', gamesPage], loto: ['🎱', 'Loto', loto], config: ['⚙️', 'Réglages', config] };
let main, timer, tab;
const stop = () => clearInterval(timer);

function shell() {
  main = h('main', {});
  const nav = h('nav', { 'aria-label': 'Pages' }, h('div', { class: 'logo' }, 'Party', h('b', {}, 'Broc')),
    Object.entries(TABS).map(([k, [ic, label]]) => h('button', { 'data-k': k, onclick: () => { if (k === 'players') playerKey = null; if (location.hash === `#${k}`) route(); else location.hash = k; } }, h('span', { 'aria-hidden': 'true' }, ic), label)),
    h('button', { class: 'out', onclick: act(async () => { await call('logout'); stop(); start(); }) }, h('span', { 'aria-hidden': 'true' }, '↩'), 'Se déconnecter'));
  $app.replaceChildren(h('div', { class: 'shell' }, nav, main));
  route();
}
function route() {
  if (!main?.isConnected) return;
  tab = TABS[location.hash.slice(1)] ? location.hash.slice(1) : 'home';
  for (const b of document.querySelectorAll('nav button[data-k]')) {
    if (b.dataset.k === tab) { b.setAttribute('aria-current', 'page'); b.scrollIntoView({ block: 'nearest', inline: 'center' }); } else b.removeAttribute('aria-current');
  }
  stop();
  main.replaceChildren(h('p', { class: 'muted' }, 'Chargement…'));
  window.scrollTo(0, 0);
  TABS[tab][2]().catch(fail);
}
const fail = (e) => main.replaceChildren(h('h1', {}, TABS[tab][1]), h('div', { class: 'card' }, h('p', { class: 'err' }, e.message), h('div', {}, h('button', { class: 'btn', onclick: route }, 'Réessayer'))));
window.addEventListener('hashchange', route);

// ------------------------------------------------------------ 1. accueil
async function home() {
  const live = h('div', { class: 'list' }), facts = h('div', {}), errs = h('div', {});
  let drawn = '';
  const refresh = async () => {
    const s = await call('home');
    if (tab !== 'home') return;
    facts.replaceChildren(homeFacts(s));
    errs.replaceChildren(s.errors.length ? h('div', { class: 'card' }, h('h2', {}, 'Dernières erreurs'), logBox(s.errors)) : '');
    // Rien de neuf : on ne redessine pas (un menu ouvert ou le focus serait perdu)
    const key = JSON.stringify(s.rooms) + Math.floor(s.now / 60000);
    if (key !== drawn) { drawn = key; live.replaceChildren(...(s.rooms.length ? s.rooms.map((r) => roomCard(r, s.now, refresh)) : [h('p', { class: 'card empty' }, 'Aucun salon ouvert. Il apparaîtra ici dès qu’une TV affichera PartyBroc.')])); }
  };
  await refresh();
  const msg = h('input', { type: 'text', maxlength: 120, placeholder: 'Ex. : on passe à table !', 'aria-label': 'Message' });
  live.className = 'cols';
  main.replaceChildren(h('h1', {}, 'Accueil'), facts, live,
    h('form', { class: 'card', onsubmit: async (ev) => {
      ev.preventDefault();
      try { const r = await call('tv_message', { text: msg.value }); toast(`Affiché sur ${pl(r.screens, 'écran')}`); msg.value = ''; } catch (e) { toast(e.message, true); }
    } }, h('h2', {}, 'Message sur la TV'), h('div', { class: 'row' }, h('div', { class: 'grow' }, msg), h('button', { class: 'btn main' }, 'Afficher'))), errs);
  timer = setInterval(() => refresh().catch(() => {}), 4000);
}
function homeFacts(s) {
  const f = (k, v) => h('div', {}, h('dt', {}, k), h('dd', {}, v));
  const here = s.rooms.reduce((a, r) => a + r.players.filter((p) => p.connected && !p.bot).length, 0);
  return h('dl', { class: 'card' }, h('div', { class: 'facts' },
    f('Salons ouverts', n(s.rooms.length)), f('Joueurs connectés', n(here)),
    f('Base de données', s.db === null ? h('span', { class: 'tag no' }, 'Pas configurée') : h('span', { class: `tag ${s.db ? 'ok' : 'no'}` }, s.db ? 'Connectée' : 'Ne répond pas')),
    f('Version', (s.site || s.code || '?').split('+')[0]), f('Démarré depuis', dur((s.now - s.upSince) / 1000)), f('Mémoire', `${n(s.memory)} Mo`)));
}
function roomCard(r, now, refresh) {
  const code = r.code;
  const does = (name, body, done) => async () => { await call(name, { code, ...body }); toast(done); await refresh(); };
  const playing = r.game || r.soiree;
  return h('div', { class: 'card' },
    h('div', { class: 'row between' }, h('h2', {}, code), h('div', { class: 'row' }, r.perm && h('span', { class: 'tag' }, 'permanent'), h('span', { class: 'tag' }, r.tvs ? pl(r.tvs, 'écran') : 'sans écran'))),
    h('p', {}, r.game ? [h('b', {}, r.game.title), ` depuis ${dur((now - r.game.since) / 1000)}`] : 'Au salon', r.soiree && h('span', { class: 'muted' }, `, soirée : jeu ${r.soiree.index + 1} sur ${r.soiree.total}`)),
    r.shown && h('div', { class: 'row between' }, h('p', { class: 'grow muted' }, `« ${r.shown.text} »`),
      h('button', { class: 'btn sm', onclick: () => { contentState = { key: r.shown.key, q: r.shown.find, page: 0, state: 'all', category: '' }; location.hash = 'content'; } }, 'Corriger')),
    r.players.length ? h('div', { class: 'players' }, r.players.map((p) => h('button', { class: `chip${p.connected ? '' : ' away'}`, onclick: () => playerBox(r, p, does) }, `${p.emoji} ${p.name}${p.pid === r.hostPid ? ' 👑' : ''}${p.connected ? '' : ' (parti)'}`))) : h('p', { class: 'empty' }, 'Personne pour l’instant'),
    h('div', { class: 'row' },
      playing && h('button', { class: 'btn', onclick: () => confirmBox('Arrêter la partie ?', 'Tout le monde revient au salon. Les points déjà gagnés sont gardés.', 'Arrêter la partie', does('room_stop', {}, 'Partie arrêtée')) }, 'Arrêter la partie'),
      h('button', { class: 'btn bad', onclick: () => confirmBox(`Fermer le salon ${code} ?`, r.perm ? 'Tout le monde est déconnecté. Le salon permanent et ses scores sont gardés.' : 'Tout le monde est déconnecté et le salon disparaît.', 'Fermer le salon', does('room_close', {}, 'Salon fermé')) }, 'Fermer le salon')));
}
function playerBox(r, p, does) {
  const go = (fn) => act(async () => { await fn(); d.close(); });
  const d = dialog(`${p.emoji} ${p.name}`, h('div', { class: 'row' },
    h('p', { class: 'muted grow' }, `${pl(p.score, 'point')}${p.bot ? ', robot' : ''}`),
    !p.bot && p.connected && p.pid !== r.hostPid && h('button', { class: 'btn', type: 'button', onclick: go(does('room_host', { pid: p.pid }, `${p.name} est l’hôte`)) }, 'Nommer hôte'),
    h('button', { class: 'btn bad', type: 'button', onclick: go(does('room_kick', { pid: p.pid }, `${p.name} est sorti du salon`)) }, 'Sortir du salon')));
}
const logBox = (lines) => h('pre', { class: 'log', tabindex: 0 }, lines.map((l) => h('div', { class: `l-${l.level}` }, `${new Date(l.at).toLocaleString('fr-FR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' })}  ${l.text}`)));

// ------------------------------------------------------------ 2. questions
let contentState = { key: 'quiz', q: '', page: 0, state: 'all', category: '' };
async function contentPage() {
  const { lists } = await call('content');
  const st = contentState;
  const L = lists.find((l) => l.key === st.key) || lists[0];
  const rows = h('div', { class: 'list' }), foot = h('div', { class: 'row between' }), count = h('span', { class: 'muted' });
  const cat = h('select', { 'aria-label': 'Catégorie', onchange: () => { st.category = cat.value; st.page = 0; load(); } });
  const search = h('input', { type: 'search', placeholder: 'Chercher un mot', value: st.q, 'aria-label': 'Chercher', oninput: () => { clearTimeout(search.t); search.t = setTimeout(() => { st.q = search.value; st.page = 0; load(); }, 250); } });
  const state = h('select', { 'aria-label': 'Afficher', onchange: () => { st.state = state.value; st.page = 0; load(); } }, [['all', 'Toutes'], ['on', 'Utilisées'], ['off', 'Désactivées']].map(([v, t]) => h('option', { value: v }, t)));
  state.value = st.state;
  let turn = 0;
  const load = async () => {
    const mine = ++turn;
    let r;
    try { r = await call('content_list', st); } catch (e) { rows.replaceChildren(h('p', { class: 'err' }, e.message)); return; }
    if (mine !== turn) return;
    count.textContent = pl(r.total, 'ligne');
    cat.hidden = !r.categories.length;
    cat.replaceChildren(h('option', { value: '' }, 'Toutes les catégories'), ...r.categories.map((c) => h('option', { value: c.category }, `${c.category} (${c.n})`)));
    cat.value = st.category;
    cats.replaceChildren(...r.categories.map((c) => h('option', { value: c.category })));
    rows.replaceChildren(...(r.rows.length ? r.rows.map((x) => rowOf(x)) : [h('p', { class: 'empty' }, 'Rien trouvé.')]));
    const pages = Math.ceil(r.total / r.size);
    foot.replaceChildren(...(pages > 1 ? [h('button', { class: 'btn', disabled: st.page === 0, onclick: () => { st.page--; load(); } }, 'Précédentes'), h('span', { class: 'muted num' }, `Page ${st.page + 1} sur ${pages}`), h('button', { class: 'btn', disabled: st.page >= pages - 1, onclick: () => { st.page++; load(); } }, 'Suivantes')] : []));
  };
  const nameOf = (f, v) => (f.type === 'choice' ? f.names[f.values.findIndex((x) => x === v)] ?? v : v);
  const rowOf = (x) => {
    const rest = L.fields.filter((f) => f.k !== L.main && x[f.k] !== '' && x[f.k] != null);
    const good = rest.find((f) => /^(good|answer|truth|price)$/.test(f.k));
    const el = h('div', { class: `item wrap${x.active ? '' : ' off'}` },
      h('div', { class: 'txt' }, h('div', {}, x[L.main], good && [' ', h('b', {}, `→ ${good.k === 'price' ? new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR' }).format(x.price) : nameOf(good, x[good.k])}`)]),
        h('div', { class: 'small muted' }, [!x.active && 'Désactivée', ...rest.filter((f) => f !== good && !/^(bad|wrong)\d$/.test(f.k)).map((f) => nameOf(f, x[f.k]))].filter(Boolean).join(' · '))),
      h('button', { class: 'btn sm', onclick: () => edit(x) }, 'Modifier'),
      h('button', { class: 'btn sm', onclick: act(async () => { await call('content_active', { key: L.key, id: x.id, on: !x.active }); x.active = !x.active; el.replaceWith(rowOf(x)); toast(x.active ? 'Utilisée de nouveau' : 'Désactivée : elle ne sortira plus'); }) }, x.active ? 'Désactiver' : 'Réactiver'));
    return el;
  };
  const cats = h('datalist', { id: 'cats' });
  const edit = (x) => {
    const inputs = {};
    const body = h('div', { class: 'form' }, L.fields.map((f) => {
      const v = x?.[f.k];
      const el = f.type === 'choice' ? h('select', {}, f.values.map((o, i) => h('option', { value: String(o) }, f.names[i])))
        : f.type === 'long' ? h('textarea', { maxlength: f.max }) : h('input', { type: 'text', maxlength: f.max, inputmode: f.type === 'number' ? 'decimal' : null, list: f.list ? 'cats' : null });
      if (v != null) el.value = String(v); else if (f.k === 'category' && st.category) el.value = st.category;
      inputs[f.k] = el;
      return field(f.required ? f.label : `${f.label} (facultatif)`, el, f.type === 'long' || f.type === 'choice' && f.values.length < 2);
    }));
    const d = dialog(x ? 'Modifier' : `Ajouter : ${L.title}`, h('div', { class: 'stack' }, h('p', { class: 'muted small' }, L.note), body), {
      ok: x ? 'Enregistrer' : 'Ajouter',
      onOk: async () => { await call('content_save', { key: L.key, id: x?.id, row: Object.fromEntries(Object.entries(inputs).map(([k, e]) => [k, e.value])) }); toast(x ? 'Enregistré' : 'Ajoutée'); await load(); },
    });
    if (x) {
      d.querySelector('form > .row:last-child').append(h('button', { class: 'btn bad', type: 'button', onclick: () => {
        confirmBox('Supprimer pour de bon ?', 'Relancer le fichier SQL du jeu la remettrait. Pour l’écarter durablement, utilise plutôt « Désactiver ».', 'Supprimer', async () => { await call('content_delete', { key: L.key, id: x.id }); d.close(); toast('Supprimée'); await load(); });
      } }, 'Supprimer'));
    }
  };
  const bulk = () => {
    const t = h('textarea', { rows: 9, 'aria-label': 'Lignes à ajouter' });
    dialog(`Ajouter plusieurs : ${L.title}`, h('div', { class: 'form' },
      h('p', { class: 'wide' }, 'Une ligne par question, les cases séparées par un point-virgule, dans cet ordre :'),
      h('p', { class: 'wide muted' }, L.fields.map((f) => (f.type === 'choice' ? `${f.label} (${f.names.join(' / ')})` : f.label)).join(' ; ')),
      h('div', { class: 'wide' }, t)), {
      ok: 'Ajouter', onOk: async () => {
        const r = await call('content_bulk', { key: L.key, text: t.value });
        await load();
        if (r.errors.length) {
          // On garde seulement les lignes refusées, à corriger
          const bad = r.errors.map((e) => Number(/\d+/.exec(e)[0]) - 1), lines = t.value.split('\n').filter((l) => l.trim());
          t.value = bad.map((i) => lines[i]).join('\n');
          throw new Error(`${pl(r.added, 'ajoutée')}. À corriger : ${r.errors.slice(0, 5).map((e) => e.replace(/^Ligne \d+ : /, '')).join(' ; ')}`);
        }
        toast(pl(r.added, 'ajoutée'));
      },
    });
  };
  main.replaceChildren(cats, h('h1', {}, 'Questions'),
    h('div', { class: 'picker' }, lists.map((l) => h('button', { 'aria-pressed': String(l.key === L.key), onclick: () => { contentState = { key: l.key, q: '', page: 0, state: 'all', category: '' }; contentPage().catch(fail); } }, l.title, h('span', { class: 'muted num small' }, l.n === null ? 'SQL à lancer' : n(l.n))))),
    h('div', { class: 'card' },
      h('div', { class: 'row between' }, h('div', { class: 'grow' }, h('h2', {}, L.title), h('p', { class: 'muted small' }, L.note)), h('div', { class: 'row' }, h('button', { class: 'btn', onclick: bulk }, 'Ajouter plusieurs'), h('button', { class: 'btn main', onclick: () => edit(null) }, 'Ajouter'))),
      h('div', { class: 'row' }, h('div', { class: 'grow' }, search), h('div', {}, cat), h('div', {}, state)), h('div', {}, count), rows, foot));
  await load();
}

// ------------------------------------------------------------ 3. salons permanents
async function perms() {
  const { rooms } = await call('perms');
  const create = () => {
    const name = h('input', { type: 'text', maxlength: 24, autocomplete: 'off', required: true }), pw = h('input', { type: 'text', maxlength: 64, autocomplete: 'off', required: true });
    dialog('Nouveau salon permanent', h('div', { class: 'form' }, field('Nom (5 à 12 lettres)', name), field('Mot de passe (4 caractères minimum)', pw)), { ok: 'Créer le salon', onOk: async () => {
      const r = await call('perm_create', { code: name.value, password: pw.value }); toast(`Salon ${r.code} créé`); await perms();
    } });
  };
  main.replaceChildren(h('div', { class: 'head' }, h('h1', {}, 'Salons permanents'), h('button', { class: 'btn main', onclick: create }, 'Créer un salon')), ...(rooms.length ? rooms.map(permCard) : [h('p', { class: 'card empty' }, 'Aucun salon permanent. Crée-le ici, puis ouvre-le sur la TV avec « Salon permanent ».')]));
}
function permCard(r) {
  const code = r.code;
  const does = async (name, body, done) => { await call(name, { code, ...body }); toast(done); await perms(); };
  const pass = () => {
    const pw = h('input', { type: 'text', autocomplete: 'off', required: true, maxlength: 64 });
    const forget = h('input', { type: 'checkbox' });
    dialog(`Mot de passe de ${code}`, h('div', { class: 'form' }, field('Nouveau mot de passe', pw, true), h('label', { class: 'switch wide' }, forget, h('span', {}, 'Le redemander à tous les téléphones et écrans déjà connus'))), { onOk: () => does('perm_password', { password: pw.value, forget: forget.checked }, 'Mot de passe changé') });
  };
  const reset = () => {
    const what = h('select', {}, h('option', { value: 'day' }, 'Seulement aujourd’hui'), h('option', { value: 'all' }, 'Tout : total, jours et statistiques'));
    dialog(`Remettre à zéro : ${code}`, h('div', { class: 'stack' }, field('Quels scores ?', what), h('p', { class: 'muted small' }, 'Les joueurs restent. On ne peut pas revenir en arrière.')), { ok: 'Remettre à zéro', danger: true, onOk: () => does('perm_reset', { what: what.value }, 'Scores remis à zéro') });
  };
  const del = () => {
    const c = h('input', { type: 'text', autocomplete: 'off' });
    dialog(`Supprimer ${code} ?`, h('div', { class: 'stack' }, h('p', {}, 'Le salon, ses joueurs, leurs scores et ses expressions du Loto disparaissent pour de bon.'), field(`Écris ${code} pour confirmer`, c)), { ok: 'Supprimer le salon', danger: true, onOk: () => does('perm_delete', { confirm: c.value }, 'Salon supprimé') });
  };
  const member = (p) => {
    const name = h('input', { type: 'text', value: p.name, maxlength: 16 });
    const others = r.members.filter((x) => x.id !== p.id);
    const d = dialog(`${p.emoji} ${p.name}`, field('Pseudo', name), { onOk: () => does('member_rename', { id: p.id, name: name.value }, 'Pseudo changé') });
    d.querySelector('form > .row:last-child').append(
      others.length ? h('button', { class: 'btn', type: 'button', onclick: () => {
        const to = h('select', {}, others.map((x) => h('option', { value: x.id }, `${x.name} (${pl(x.score, 'point')})`)));
        dialog(`Fusionner ${p.name}`, h('div', { class: 'stack' }, field('C’est la même personne que', to), h('p', { class: 'muted small' }, `Tous les points et parties de ${p.name} passent à ce joueur, et ${p.name} disparaît.`)), { ok: 'Fusionner', danger: true, onOk: async () => { await does('member_merge', { from: p.id, to: to.value }, 'Joueurs fusionnés'); d.close(); } });
      } }, 'Fusionner') : '',
      h('button', { class: 'btn bad', type: 'button', onclick: () => confirmBox(`Retirer ${p.name} ?`, 'Ses points et ses statistiques dans ce salon sont supprimés.', 'Retirer', async () => { await does('member_remove', { id: p.id }, `${p.name} retiré`); d.close(); }) }, 'Retirer'));
  };
  return h('div', { class: 'card' },
    h('div', { class: 'row between' }, h('h2', {}, code), r.playing ? h('span', { class: 'tag blue' }, 'Partie en cours') : r.open ? h('span', { class: 'tag ok' }, 'Ouvert') : h('span', { class: 'muted small' }, `Dernière fois : ${when(r.last_used_at)}`)),
    r.members.length ? h('div', { class: 'scroll' }, h('table', {}, h('thead', {}, h('tr', {}, h('th', {}, 'Joueur'), h('th', { class: 'r' }, 'Aujourd’hui'), h('th', { class: 'r' }, 'Total'), h('th', { class: 'r' }, 'Parties'), h('th', { class: 'opt' }, 'Vu'), h('th', {}, h('span', { hidden: true }, 'Actions')))),
      h('tbody', {}, r.members.map((p) => h('tr', {}, h('td', {}, h('button', { class: 'link', onclick: () => openPlayer(`m:${code}:${p.id}`) }, `${p.emoji} ${p.name}`)), h('td', { class: 'r num' }, n(p.today)), h('td', { class: 'r num' }, n(p.score)), h('td', { class: 'r num' }, n(p.games)), h('td', { class: 'opt' }, p.here ? h('span', { class: 'tag ok' }, 'connecté') : when(p.seen)), h('td', { class: 'r' }, h('button', { class: 'btn sm', 'aria-label': `Modifier ${p.name}`, onclick: () => member(p) }, 'Modifier'))))))) : h('p', { class: 'empty' }, 'Aucun joueur.'),
    h('div', { class: 'row' }, h('button', { class: 'btn', onclick: pass }, 'Changer le mot de passe'), h('button', { class: 'btn', onclick: reset }, 'Remettre les scores à zéro'), h('button', { class: 'btn bad', onclick: del }, 'Supprimer le salon')));
}

// ------------------------------------------------------------ 4. statistiques
let statDays = 0;
async function stats() {
  const s = await call('stats', { days: statDays });
  const sel = h('select', { 'aria-label': 'Période', onchange: () => { statDays = Number(sel.value); stats().catch(fail); } }, [[0, 'Depuis le début'], [365, '12 derniers mois'], [30, '30 derniers jours'], [7, '7 derniers jours'], [1, '24 dernières heures']].map(([v, t]) => h('option', { value: v }, t)));
  sel.value = String(statDays);
  const max = Math.max(1, ...s.games.map((g) => g.n));
  const f = (k, v) => h('div', {}, h('dt', {}, k), h('dd', {}, v));
  main.replaceChildren(h('div', { class: 'head' }, h('h1', {}, 'Statistiques'), h('div', {}, sel)),
    h('dl', { class: 'card' }, h('div', { class: 'facts' }, f('Parties jouées', n(s.total.games)), f('Soirées', n(s.total.parties)), f('Temps de jeu', dur(s.total.sec)))),
    h('div', { class: 'cols' },
      h('div', { class: 'card' }, h('h2', {}, 'Jeux les plus joués'), s.games.length ? h('div', { class: 'bars' }, s.games.map((g) => [h('span', {}, `${g.emoji} ${g.title}`), h('div', { title: `${g.title} : ${pl(g.n, 'partie')}, ${dur(g.sec)} en moyenne` }, h('i', { width: `${(g.n / max) * 100}%` })), h('span', { class: 'num' }, n(g.n))])) : h('p', { class: 'empty' }, 'Aucune partie sur cette période.'),
        s.never.length ? h('p', { class: 'muted small' }, `Pas joués : ${s.never.map((g) => g.title).join(', ')}.`) : ''),
      h('div', { class: 'card' }, h('h2', {}, 'Meilleurs scores'), s.best.length ? h('div', { class: 'scroll' }, h('table', {}, h('thead', {}, h('tr', {}, h('th', {}, 'Jeu'), h('th', {}, 'Joueur'), h('th', { class: 'r' }, 'Score'))), h('tbody', {}, s.best.map((g) => h('tr', { title: `${g.code}, ${when(g.at)}` }, h('td', {}, `${g.emoji} ${g.title}`), h('td', {}, g.name), h('td', { class: 'r num' }, n(g.score))))))) : h('p', { class: 'empty' }, 'Rien pour l’instant.'))),
    h('div', { class: 'card' }, h('h2', {}, 'Parties récentes'), s.recent.length ? h('div', { class: 'scroll' }, h('table', {}, h('thead', {}, h('tr', {}, h('th', {}, 'Quand'), h('th', {}, 'Jeu'), h('th', {}, 'Salon'), h('th', { class: 'r' }, 'Joueurs'), h('th', { class: 'r' }, 'Durée'), h('th', {}, 'Vainqueur'))),
      h('tbody', {}, s.recent.map((g) => h('tr', {}, h('td', {}, when(g.at)), h('td', {}, `${g.emoji} ${g.title}`), h('td', {}, g.code), h('td', { class: 'r num' }, g.players), h('td', { class: 'r num' }, dur(g.sec)), h('td', {}, g.score > 0 ? `${g.winner || 'Robot'} (${n(g.score)})` : 'personne')))))) : h('p', { class: 'empty' }, 'Rien pour l’instant.')));
}

// ------------------------------------------------------------ joueurs
let playerKey = null, playerQ = '', playerSort = 'games';
function openPlayer(key) { playerKey = key; if (location.hash === '#players') route(); else location.hash = 'players'; }
const pct = (a, b) => (b ? `${Math.round((a / b) * 100)} %` : '0 %');
const dayName = (d) => new Date(`${d}T12:00`).toLocaleDateString('fr-FR', { day: 'numeric', month: 'short' });
const nth = (r) => (r === 1 ? '1er' : `${r}e`);

async function playersPage() {
  if (playerKey) return playerSheet(playerKey);
  const { players } = await call('players');
  const body = h('tbody', {}), count = h('span', { class: 'muted' });
  const flat = (s) => s.normalize('NFKD').replace(/\p{M}/gu, '').toLowerCase();
  const sorts = { games: ['Parties jouées', (a, b) => b.games - a.games], wins: ['Victoires', (a, b) => b.wins - a.wins], rate: ['% de victoires', (a, b) => b.wins / (b.games || 1) - a.wins / (a.games || 1)],
    points: ['Points', (a, b) => b.points - a.points], last: ['Dernière visite', (a, b) => new Date(b.last) - new Date(a.last)], name: ['Pseudo', (a, b) => a.name.localeCompare(b.name, 'fr')] };
  const draw = () => {
    const l = players.filter((p) => flat(`${p.name} ${p.code || ''}`).includes(flat(playerQ.trim()))).sort(sorts[playerSort][1]);
    count.textContent = `${pl(l.length, 'joueur')}, dont ${pl(l.filter((p) => p.online).length, 'connecté')}`;
    body.replaceChildren(...l.map((p) => h('tr', {}, h('td', {}, h('button', { class: 'link', onclick: () => openPlayer(p.key) }, `${p.emoji ? `${p.emoji} ` : ''}${p.name}`)),
      h('td', {}, p.code ? p.code : h('span', { class: 'muted' }, 'salons normaux')), h('td', { class: 'r num' }, n(p.games)), h('td', { class: 'r num' }, n(p.wins)), h('td', { class: 'r num' }, pct(p.wins, p.games)),
      h('td', { class: 'r num' }, n(p.points)), h('td', { class: 'r num' }, dur(p.sec)), h('td', {}, p.online ? h('span', { class: 'tag ok' }, `dans ${p.online}`) : when(p.last)))));
  };
  const q = h('input', { type: 'search', placeholder: 'Chercher un pseudo ou un salon', 'aria-label': 'Chercher', value: playerQ, oninput: () => { playerQ = q.value; draw(); } });
  const sort = h('select', { 'aria-label': 'Trier par', onchange: () => { playerSort = sort.value; draw(); } }, Object.entries(sorts).map(([k, [t]]) => h('option', { value: k }, t)));
  sort.value = playerSort;
  draw();
  main.replaceChildren(h('h1', {}, 'Joueurs'), h('div', { class: 'card' }, h('div', { class: 'row' }, h('div', { class: 'grow' }, q), h('div', {}, sort)), count,
    players.length ? h('div', { class: 'scroll' }, h('table', {}, h('thead', {}, h('tr', {}, h('th', {}, 'Joueur'), h('th', {}, 'Salon'), h('th', { class: 'r' }, 'Parties'), h('th', { class: 'r' }, 'Victoires'), h('th', { class: 'r' }, '%'), h('th', { class: 'r' }, 'Points'), h('th', { class: 'r' }, 'Temps'), h('th', {}, 'Vu'))), body)) : h('p', { class: 'empty' }, 'Personne n’a encore joué.'),
    h('p', { class: 'muted small' }, 'Dans les salons normaux, on ne reconnaît quelqu’un qu’à son pseudo : deux personnes avec le même pseudo sont comptées ensemble. Les robots ne sont pas dans la liste.')));
}

async function playerSheet(key) {
  const back = h('button', { class: 'btn', onclick: () => { playerKey = null; route(); } }, '← Tous les joueurs');
  let s;
  try { s = await call('player', { key }); } catch (e) { playerKey = null; throw e; }
  const f = (k, v) => h('div', {}, h('dt', {}, k), h('dd', {}, v));
  const th = (t, r) => h('th', { class: r ? 'r' : null }, t), num = (v) => h('td', { class: 'r num' }, v);
  const table = (heads, rows) => h('div', { class: 'scroll' }, h('table', {}, h('thead', {}, h('tr', {}, heads.map((x) => (Array.isArray(x) ? th(x[0], true) : th(x))))), h('tbody', {}, rows)));
  const max = Math.max(1, ...s.days.map((d) => d.points));
  const bestGame = [...s.byGame].filter((g) => g.n >= 2 && g.wins).sort((a, b) => b.wins / b.n - a.wins / a.n || b.n - a.n)[0];
  main.replaceChildren(h('div', {}, back),
    h('div', { class: 'head' }, h('h1', {}, `${s.emoji ? `${s.emoji} ` : ''}${s.name}`), h('div', { class: 'row' }, s.online && h('span', { class: 'tag ok' }, `connecté dans ${s.online}`), h('span', { class: 'tag' }, s.code ? `salon ${s.code}` : 'salons normaux'),
      s.code && h('button', { class: 'btn sm', onclick: () => { location.hash = 'perms'; } }, 'Modifier dans son salon'))),
    s.names.length ? h('p', { class: 'muted' }, `Aussi vu sous : ${s.names.join(', ')}`) : '',
    h('dl', { class: 'card' }, h('div', { class: 'facts' }, f('Parties', n(s.games)), f('Victoires', `${n(s.wins)} (${pct(s.wins, s.games)})`), f('Points gagnés', n(s.points)), s.total !== null && f('Total du salon', n(s.total)),
      f('Soirées', n(s.parties)), f('Temps de jeu', dur(s.sec)), f('Première visite', when(s.first)), f('Dernière visite', when(s.last)),
      s.byGame[0] && f('Joue le plus à', `${s.byGame[0].emoji} ${s.byGame[0].title}`), bestGame && f('Son meilleur jeu', `${bestGame.emoji} ${bestGame.title}`))),
    ...(s.games ? [
      h('div', { class: 'card' }, h('h2', {}, 'Jeu par jeu'), table(['Jeu', ['Parties'], ['Victoires'], ['%'], ['Meilleur'], ['Moyenne'], ['Place moy.'], ['Temps']],
        s.byGame.map((g) => h('tr', {}, h('td', {}, `${g.emoji} ${g.title}`), num(n(g.n)), num(n(g.wins)), num(pct(g.wins, g.n)), num(n(g.best)), num(n(g.avg)), num(g.rank.toLocaleString('fr-FR', { maximumFractionDigits: 1 })), num(dur(g.sec)))))),
      h('div', { class: 'cols' },
        h('div', { class: 'card' }, h('h2', {}, 'Points par journée'), h('div', { class: 'bars' }, s.days.map((d) => [h('span', {}, dayName(d.day)), h('div', { title: `${pl(d.games, 'partie')}, ${pl(d.wins, 'victoire')}` }, h('i', { width: `${(d.points / max) * 100}%` })), h('span', { class: 'num' }, n(d.points))]))),
        h('div', { class: 'card' }, h('h2', {}, 'Contre qui'), s.rivals.length ? table(['Adversaire', ['Ensemble'], ['Devant'], ['Derrière']], s.rivals.map((r) => h('tr', {}, h('td', {}, h('button', { class: 'link', onclick: () => openPlayer(r.key) }, r.name)), num(n(r.n)), num(n(r.ahead)), num(n(r.behind))))) : h('p', { class: 'empty' }, 'Il a toujours joué seul ou avec des robots.'))),
      h('div', { class: 'card' }, h('h2', {}, 'Dernières parties'), table(['Quand', 'Jeu', 'Salon', ['Place'], ['Score']], s.recent.map((g) => h('tr', {}, h('td', {}, when(g.at)), h('td', {}, `${g.emoji} ${g.title}`), h('td', {}, g.code), num(g.score > 0 ? `${g.won ? '🏆 ' : ''}${nth(g.rank)} sur ${g.nb}` : `sur ${g.nb}`), num(n(g.score)))))),
    ] : [h('p', { class: 'card empty' }, 'Aucune partie terminée pour l’instant.')]));
}

// ------------------------------------------------------------ jeux
async function gamesPage() {
  const s = await call('games');
  const row = (g) => {
    const i = h('input', { type: 'checkbox', role: 'switch', checked: g.on, onchange: async () => { try { await call('game_show', { id: g.id, on: i.checked }); toast(`${g.title} ${i.checked ? 'proposé' : 'masqué'}`); } catch (e) { i.checked = !i.checked; toast(e.message, true); } } });
    return h('div', { class: 'gm' }, h('label', { class: 'switch' }, i, h('span', {}, `${g.emoji} ${g.title}`)), h('div', { class: 'opts' }, g.options.map((o) => {
      const sel = h('select', { onchange: async () => { try { await call('game_default', { id: g.id, key: o.key, value: sel.value }); o.value = sel.value; mark(); toast('Réglage de départ enregistré'); } catch (e) { sel.value = String(o.value); toast(e.message, true); } } },
        o.values.map((v) => h('option', { value: String(v) }, String(v))));
      sel.value = String(o.value);
      const el = field(o.label, sel);
      const mark = () => { const own = String(o.value) !== String(o.def); el.classList.toggle('own', own); el.firstChild.data = own ? `${o.label} (d’origine : ${o.def})` : o.label; };
      mark();
      return el;
    })));
  };
  const add = () => {
    const link = h('input', { type: 'text', autocomplete: 'off', placeholder: 'https://www.deezer.com/fr/playlist/…' }), name = h('input', { type: 'text', maxlength: 24 }), mix = h('input', { type: 'checkbox', checked: true });
    const info = h('p', { class: 'muted small' }, 'La playlist doit être publique. Les musiques sans extrait ou aux paroles explicites sont écartées.');
    let found = null;
    const more = h('div', { class: 'stack', hidden: true }, field('Nom affiché dans le jeu', name), h('label', { class: 'switch' }, mix, h('span', {}, 'La mettre aussi dans « Mélange »')));
    link.addEventListener('input', () => { found = null; more.hidden = true; });
    dialog('Ajouter une playlist Deezer', h('div', { class: 'stack' }, field('Adresse de la playlist', link), info, more), { ok: 'Continuer', onOk: async () => {
      if (!found) {
        found = await call('playlist_check', { link: link.value });
        info.textContent = `« ${found.title} » : ${pl(found.playable, 'musique jouable', 'musiques jouables')} sur ${n(found.total)}, ${pl(found.artists, 'artiste')}.`;
        if (!name.value) name.value = [...found.title].slice(0, 24).join('').trim();
        more.hidden = false; name.focus();
        return false;
      }
      await call('playlist_add', { id: found.id, name: name.value, mix: mix.checked }); toast('Playlist ajoutée'); await gamesPage();
    } });
  };
  const lists = h('div', { class: 'card' }, h('div', { class: 'row between' }, h('h2', {}, 'Playlists du Blind test'), h('button', { class: 'btn main', onclick: add }, 'Ajouter une playlist')),
    s.playlists.length ? h('div', { class: 'list' }, s.playlists.map((p) => {
      const mix = h('input', { type: 'checkbox', role: 'switch', checked: p.mix, onchange: async () => { try { await call('playlist_mix', { id: p.id, on: mix.checked }); toast(mix.checked ? 'Ajoutée au Mélange' : 'Retirée du Mélange'); } catch (e) { mix.checked = !mix.checked; toast(e.message, true); } } });
      return h('div', { class: 'item wrap' }, h('div', { class: 'txt' }, h('div', {}, p.name), h('div', { class: 'small muted' }, `${p.title}, ${pl(p.playable, 'musique jouable', 'musiques jouables')} à l’ajout`)), h('label', { class: 'switch' }, mix, h('span', {}, 'dans Mélange')),
        h('button', { class: 'btn sm bad', onclick: () => confirmBox(`Retirer « ${p.name} » ?`, 'Elle ne sera plus proposée au Blind test. Rien ne change sur Deezer.', 'Retirer', async () => { await call('playlist_remove', { id: p.id }); toast('Playlist retirée'); await gamesPage(); }) }, 'Retirer'));
    })) : h('p', { class: 'empty' }, 'Aucune pour l’instant.'), h('p', { class: 'muted small' }, `Déjà dans le jeu : ${s.builtin.join(', ')}.`));
  main.replaceChildren(h('h1', {}, 'Jeux'), h('p', { class: 'muted' }, 'Un jeu éteint n’apparaît plus sur les téléphones ni sur la TV. Les réglages choisis ici sont ceux de départ de chaque salon ; l’hôte peut toujours les changer.'), lists,
    ...[['societe', 'Jeux de société'], ['fun', 'Jeux fun']].map(([k, t]) => h('div', { class: 'card' }, h('h2', {}, t), h('div', { class: 'list' }, s.games.filter((g) => g.cat === k).map(row)))));
}

// ------------------------------------------------------------ 5. loto
let lotoCode = null;
async function loto() {
  const s = await call('loto', { code: lotoCode });
  if (!s.code) { main.replaceChildren(h('h1', {}, 'Loto'), h('p', { class: 'card empty' }, 'Les expressions se modifient par salon permanent. Il n’y en a pas encore.')); return; }
  const sel = h('select', { 'aria-label': 'Salon', onchange: () => { lotoCode = sel.value; loto().catch(fail); } }, s.rooms.map((c) => h('option', { value: c }, c)));
  sel.value = s.code;
  const line = (x) => {
    const el = h('div', {});
    const draw = () => {
      const input = h('input', { type: 'text', maxlength: 60, value: x.text, 'aria-label': `Expression du ${x.n}`, placeholder: 'aucune' });
      const save = async (body, done) => { await call('loto_set', { code: s.code, n: x.n, ...body }); toast(done); };
      input.addEventListener('keydown', (ev) => { if (ev.key === 'Enter') { ev.preventDefault(); const all = [...document.querySelectorAll('.nick input')]; all[all.indexOf(input) + 1]?.focus(); if (document.activeElement === input) input.blur(); } });
      input.addEventListener('change', async () => {
        const text = input.value.replace(/\s+/g, ' ').trim();
        if (text === x.text) return;
        try {
          const back = text === x.def;
          await save(back ? { reset: true } : { text }, `${x.n} enregistré`);
          x.text = text; x.custom = !back;
          el.className = `nick${x.custom ? ' own' : ''}`;
          el.lastChild.hidden = !x.custom;
        } catch (e) { toast(e.message, true); }
      });
      el.className = `nick${x.custom ? ' own' : ''}`;
      el.replaceChildren(h('div', { class: 'ball num' }, x.n), input, h('button', { class: 'btn sm', hidden: !x.custom, title: x.def ? `Remettre : ${x.def}` : 'Remettre : aucune', onclick: act(async () => { await save({ reset: true }, `${x.n} remis d’origine`); x.text = x.def; x.custom = false; draw(); }) }, 'D’origine'));
    };
    draw();
    return el;
  };
  main.replaceChildren(h('div', { class: 'head' }, h('h1', {}, 'Expressions du Loto'), h('div', { class: 'row' }, h('span', { class: 'muted' }, 'Salon'), h('div', {}, sel))),
    h('div', { class: 'card' }, h('p', { class: 'muted' }, 'Enregistré dès que tu passes à la case suivante. Vide = le numéro seul. En rose : tes expressions, lues par la voix de la TV.'), h('div', { class: 'nicks' }, s.list.map(line))));
}

// ------------------------------------------------------------ 6. réglages
async function config() {
  const s = await call('config');
  const sw = (on, label, fn) => { const i = h('input', { type: 'checkbox', role: 'switch', checked: on, onchange: async () => { try { await fn(i.checked); } catch (e) { i.checked = !i.checked; toast(e.message, true); } } }); return h('label', { class: 'switch' }, i, h('span', {}, label)); };
  const missing = (s.sql || []).filter((x) => !x.ok);
  const file = h('input', { type: 'file', accept: '.json', hidden: true, onchange: act(async () => {
    const f = file.files[0];
    if (!f) return;
    let data;
    try { data = JSON.parse(await f.text()); } catch { throw new Error('Fichier illisible'); } finally { file.value = ''; }
    const r = await call('import', { data });
    toast(`${pl(r.added, 'ajoutée')}, ${n(r.same)} déjà là${r.bad ? `, ${n(r.bad)} refusées` : ''}`);
  }) });
  const pass = () => {
    const a = h('input', { type: 'password', autocomplete: 'current-password' }), b = h('input', { type: 'password', autocomplete: 'new-password' }), c = h('input', { type: 'password', autocomplete: 'new-password' });
    dialog('Mot de passe de cette page', h('div', { class: 'form' }, field('Mot de passe actuel', a, true), field('Nouveau (8 caractères minimum)', b, true), field('Encore une fois', c, true)), { onOk: async () => {
      if (b.value !== c.value) throw new Error('Les deux nouveaux mots de passe sont différents');
      await call('password', { old: a.value, password: b.value });
      toast('Mot de passe changé, reconnecte-toi'); stop(); start();
    } });
  };
  main.replaceChildren(h('h1', {}, 'Réglages'),
    h('div', { class: 'cols' },
      h('div', { class: 'card' }, h('h2', {}, 'Accès à cette page'), sw(s.remote, 'Accès de l’extérieur de la maison', async (on) => { await call('remote', { on }); toast(on ? 'Accessible de partout, avec le mot de passe' : 'Réservée à la maison'); }),
        h('p', { class: 'muted small' }, 'Éteint : la page ne s’ouvre que depuis ton réseau. Si ton téléphone est refusé alors qu’il est sur le Wi-Fi, allume cet accès depuis le PC du serveur.'), h('div', {}, h('button', { class: 'btn', onclick: pass }, 'Changer le mot de passe'))),
      h('div', { class: 'card' }, h('h2', {}, 'Sauvegarde des questions'), h('p', { class: 'muted small' }, 'Un fichier avec toutes les listes. Le remettre ajoute ce qui manque, sans rien effacer.'), h('div', { class: 'row' },
        h('button', { class: 'btn', onclick: act(async () => {
          const { data } = await call('export');
          const a = h('a', { href: URL.createObjectURL(new Blob([JSON.stringify(data, null, 1)], { type: 'application/json' })), download: `partybroc-questions-${data.date.slice(0, 10)}.json` });
          a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 10000);
        }) }, 'Télécharger'), h('button', { class: 'btn', onclick: () => file.click() }, 'Remettre un fichier'), file)),
      h('div', { class: 'card' }, h('h2', {}, 'Installation'),
        h('div', { class: 'row' }, h('span', {}, 'Fichiers SQL'), !s.sql ? h('span', { class: 'tag no' }, 'base injoignable') : missing.length ? missing.map((x) => h('span', { class: 'tag no' }, `${x.file} à lancer`)) : h('span', { class: 'tag ok' }, `les ${s.sql.length} sont lancés`)),
        h('div', { class: 'row' }, h('span', {}, 'Clé TMDB (Quiz cinéma)'), h('span', { class: `tag ${s.tmdb ? 'ok' : 'no'}` }, s.tmdb ? 'présente' : 'absente')))),
    h('div', { class: 'card' }, h('div', { class: 'row between' }, h('h2', {}, 'Journal du serveur'), h('button', { class: 'btn sm', onclick: () => config().catch(fail) }, 'Actualiser')), logBox(s.journal)));
}

start();
