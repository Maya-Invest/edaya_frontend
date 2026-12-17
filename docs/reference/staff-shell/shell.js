'use strict'
const $ = (id) => document.getElementById(id),
  one = (q, root = document) => root.querySelector(q)
const main = $('main'),
  mobile = $('mobile'),
  detail = $('detail'),
  modal = $('modal'),
  popup = $('popup'),
  manual = $('manual')
const esc = (v) =>
  String(v)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
const paths = {
  down: 'M6 9l6 6 6-6',
  up: 'M6 15l6-6 6 6',
  left: 'M15 18l-6-6 6-6',
  right: 'M9 18l6-6-6-6',
  school: 'M3 22V9l9-6 9 6v13M1 22h22M9 22v-7h6v7M12 8v3M10.5 9.5h3',
  people:
    'M15 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M12 7.5a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0M16 4a3.5 3.5 0 0 1 0 7M22 21v-2a4 4 0 0 0-4-4',
  home: 'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
  cap: 'M2 9l10-5 10 5-10 5zM6 11v6q6 5 12 0v-6M22 9v8',
  globe: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M2 12h20M12 2q8 10 0 20-8-10 0-20',
  book: 'M12 6Q6 3 2 5v15q5-2 10 0 5-2 10 0V5q-4-2-10 1v14',
  nav: 'M3 4h18v16H3zM9 4v16',
  close: 'M6 6l12 12M6 18L18 6',
  search: 'M17 10a7 7 0 1 1-14 0 7 7 0 0 1 14 0M15 15l6 6',
  filter: 'M3 7h4m4 0h10M3 17h10m4 0h4M11 7a2 2 0 1 1-4 0 2 2 0 1 1 4 0M17 17a2 2 0 1 1-4 0 2 2 0 1 1 4 0',
  more: 'M5 12h.2M12 12h.2M19 12h.2',
  edit: 'M4 17l13-13 3 3L7 20l-4 1zM15 6l3 3',
  sort: 'M8 8l4-4 4 4M8 16l4 4 4-4',
  back: 'M20 12H4m7-7-7 7 7 7',
  check: 'M4 13l5 5L20 6',
}
function icon(k) {
  return (
    '<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="' +
    (k === 'more' ? 3.5 : 1.8) +
    '" stroke-linecap="round" stroke-linejoin="round"><path d="' +
    paths[k] +
    '"/></svg>'
  )
}
function btn(key, label, glyph = '', extra = '') {
  return (
    '<button type="button" data-action="' + key + '" ' + extra + '>' + iconIf(glyph) + label + '</button>'
  )
}
function iconIf(k) {
  return k ? icon(k) : ''
}
const ib = (action, label, glyph, extra = '') =>
  btn(action, '', glyph, 'class="icon" aria-label="' + esc(label) + '" title="' + esc(label) + '" ' + extra)
const desktop = matchMedia('(min-width:1024px)')
let fr = false,
  fold = false,
  expanded = true,
  scope = 0,
  year = 0,
  preview = 0,
  yearPreview = 0,
  selected = null,
  hiddenCols = new Set()
const t = (en, f) => (fr ? f : en)
const schools = ['École des Lilas', 'Collège Horizon', 'École du Parc']
const years = [['2026 – 2027', '2025 – 2026'], ['2027 – 2028', '2026 – 2027'], []]
const people = [
  'Aïcha Koné',
  'Alex Kouassi',
  'Aminata Traoré',
  'Armand N’Guessan',
  'Aya Yao',
  'Clara Diabaté',
  'Élie Bamba',
  'Fatou Kamara',
  'Inès Coulibaly',
  'Kevin Ouattara',
  'Marie Diallo',
  'Nathan Touré',
  'Salimata Sylla',
  'Yann Koffi',
]
const guardians = [
  'Mariam',
  'Joseph',
  'Ibrahim',
  'Estelle',
  'Aline',
  'Sébastien',
  'Fatima',
  'Idriss',
  'Gloria',
  'Louise',
  'Amadou',
  'Chantal',
  'Ousmane',
  'Nadia',
]
const rows = people.map((name, i) => ({
  name,
  id: 's' + (i + 1),
  gid: 'g' + (i + 1),
  guardian: guardians[i] + ' ' + name.split(' ')[1],
  i,
  code: 'EL-' + (1248 + i * 7),
  global: 'EDY-' + (820146 + i * 29),
  room: ['6e A', '6e B', '5e A', '4e A'][i % 4],
  pending: i === 3 || i === 10,
}))
const members = () =>
  scope === 2
    ? []
    : rows.slice(scope === 0 ? 0 : 9, scope === 0 ? (year === 0 ? 9 : 6) : (year === 0 ? 3 : 5) + 9)
const lang = () => (fr ? 'FR' : 'EN')
const students = () => t('Students', 'Élèves'),
  adults = () => t('Guardians', 'Responsables')
const yearName = () => years[scope][year] || t('No academic year', 'Aucune année scolaire')
const yearState = (s, y) =>
  s === 1 && y === 0
    ? t('Draft', 'Brouillon')
    : s === 0 && y === 1
      ? t('Archived', 'Archivée')
      : t('Published', 'Publiée')
const portrait = (name, i = 0, large = false) =>
  '<span aria-hidden="true" class="avatar a' +
  (i % 4) +
  (large ? ' large' : '') +
  '">' +
  esc(
    name
      .split(/\s+/)
      .map((s) => s[0])
      .slice(0, 2)
      .join('')
      .toUpperCase(),
  ) +
  '</span>'
const status = (r) =>
  '<span class="tag ' +
  (r.pending ? 'pending' : '') +
  '">' +
  (r.pending ? t('Pending', 'En attente') : t('Enrolled', 'Inscrit')) +
  '</span>'
const root = '/school/students',
  guard = '/school/guardians'
let route,
  origin,
  person,
  guardian,
  base,
  query,
  picked,
  popOwner,
  saveName,
  delay,
  noticeTimer,
  dirty = false
function url(path = base, params = query) {
  const q = params.toString()
  return path + (q ? '?' + q : '')
}
let generation = 0,
  pendingBack = false,
  returning = false,
  saved = false
const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)')
const session = Date.now()
function setURL(path, owner = null, push = true) {
  route = path
  origin = owner
  history[push ? 'pushState' : 'replaceState']({ owner, session, generation }, '', '#' + path)
}
function nav(path, owner = null, push = true) {
  clearTimeout(delay)
  hidePopup()
  if (mobile.open) mobile.close()
  setURL(path, owner, push)
  render()
}
function announce(text) {
  $('notice').textContent = text
  clearTimeout(noticeTimer)
  noticeTimer = setTimeout(() => ($('notice').textContent = ''), 3500)
}
function chrome() {
  $('skip').textContent = t('Skip to content', 'Aller au contenu')
  document.documentElement.lang = lang().toLowerCase()
  document.body.classList.toggle('fold', fold)
  const name = schools[scope],
    s = t('School', 'École'),
    pin = t('Pin sidebar', 'Épingler le volet'),
    collapse = t('Collapse sidebar', 'Réduire le volet')
  const link = (path, label, glyph) =>
    '<a href="#' +
    path +
    '" ' +
    (base === path ? 'aria-current="page"' : '') +
    ' title="' +
    label +
    '" aria-label="' +
    label +
    '">' +
    icon(glyph) +
    '<span>' +
    label +
    '</span></a>'
  const schoolBtn =
    '<button data-action="scope" class="scope" aria-label="' +
    name +
    ', ' +
    yearName() +
    '" title="' +
    name +
    ' · ' +
    yearName() +
    '">' +
    $('symbol').innerHTML +
    '<span><b>' +
    name +
    '</b><small>' +
    yearName() +
    '</small></span>' +
    icon('down') +
    '</button>'
  const navigation =
    schoolBtn +
    '<nav aria-label="Navigation">' +
    link('/dashboard', t('Dashboard', 'Tableau de bord'), 'home') +
    btn(
      'school',
      '<span>' + s + '</span>' + icon(expanded ? 'down' : 'right'),
      'school',
      'aria-label="' + s + '" title="' + s + '" aria-expanded="' + expanded + '"',
    ) +
    '<div class="children" ' +
    (expanded ? '' : 'hidden') +
    '>' +
    link(root, students(), 'cap') +
    link(guard, adults(), 'people') +
    '</div></nav>'
  $('sidebar').innerHTML =
    navigation +
    '<div class="foot">' +
    btn(
      'pin',
      '<span>' + (fold ? pin : collapse) + '</span>',
      'nav',
      'aria-label="' + (fold ? pin : collapse) + '" title="' + (fold ? pin : collapse) + '"',
    ) +
    '</div>'
  mobile.innerHTML =
    navigation +
    '<div class="foot">' +
    btn('closeNav', t('Close navigation', 'Fermer la navigation'), 'close') +
    '</div>'
  $('global').innerHTML =
    '<div class="cluster">' +
    ib('mobile', t('Navigation', 'Navigation'), 'nav', 'id="openNav"') +
    btn(
      'manual',
      '<span>' + t('Shell reference', 'Guide de navigation') + '</span>',
      'book',
      'id="manualButton" aria-label="' + t('Shell reference', 'Guide de navigation') + '"',
    ) +
    '</div><div class="cluster">' +
    btn(
      'language',
      lang() + icon('down'),
      'globe',
      'class="language" aria-label="' + t('Language', 'Langue') + '"',
    ) +
    btn(
      'account',
      portrait('Kady Touré', 2) +
        '<span><b>Kady Touré</b><small>' +
        t('Registrar', 'Scolarité') +
        '</small></span>' +
        icon('down'),
      '',
      'class="account" aria-label="' + t('My account', 'Mon compte') + '"',
    ) +
    '</div>'
}
function filtered() {
  const q = (query.get('q') || '').trim().toLocaleLowerCase()
  const guest = base === guard
  const result = members().filter(
    (r) =>
      (guest ? [r.guardian, r.gid] : [r.name, r.code, r.global]).some((v) =>
        v.toLocaleLowerCase().includes(q),
      ) &&
      (!query.has('class') || r.room === query.get('class')) &&
      (!query.has('status') || (r.pending ? 'pending' : 'active') === query.get('status')),
  )
  if (query.has('sort'))
    result.sort(
      (a, b) =>
        a[guest ? 'guardian' : 'name'].localeCompare(b[guest ? 'guardian' : 'name'], lang()) *
        (query.get('sortDir') === 'desc' ? -1 : 1),
    )
  return result
}
function directory() {
  if (base === '/dashboard') {
    main.innerHTML =
      '<h1>' +
      t('Dashboard', 'Tableau de bord') +
      '</h1><p class="subtle">' +
      schools[scope] +
      ' · ' +
      yearName() +
      '</p><section class="home">' +
      [root, guard]
        .map(
          (path, i) =>
            '<a href="#' +
            path +
            '">' +
            icon(i ? 'people' : 'cap') +
            (i ? adults() : students()) +
            ' · ' +
            members().length +
            icon('right') +
            '</a>',
        )
        .join('') +
      '</section>' +
      foot()
    return
  }
  const guest = base === guard
  main.innerHTML =
    '<div id="intro" class="intro"><div class="heading"><h1>' +
    (guest ? adults() : students()) +
    '</h1><span id="count"></span></div><div class="toolbar"><label class="search">' +
    icon('search') +
    '<input id="q" type="search" aria-label="' +
    t('Search', 'Rechercher') +
    '" placeholder="' +
    (guest ? t('Search guardians', 'Chercher un responsable') : t('Search students', 'Chercher un élève')) +
    '" value="' +
    esc(query.get('q') || '') +
    '"></label><div class="cluster">' +
    (guest ? '' : ib('filters', t('Filter', 'Filtrer'), 'filter', 'id="filterBtn"')) +
    ib('menu', t('Collection options', 'Options de la collection'), 'more') +
    '</div></div></div><div id="results"></div>' +
    foot()
  const field = $('q')
  field.oninput = () => {
    clearTimeout(delay)
    if (!field.value) commitSearch()
    else delay = setTimeout(commitSearch, 250)
  }
  field.onkeydown = (e) => {
    if (e.key === 'Enter' && !e.isComposing) commitSearch()
  }
  results()
}
function foot() {
  return (
    '<p class="exampleNote">' +
    t(
      'Shell preview · Fictional records · Changes last until reload',
      'Aperçu · Données fictives · Modifications temporaires',
    ) +
    '</p>'
  )
}
function commitSearch() {
  clearTimeout(delay)
  if ($('q')) updateQuery('q', $('q').value.trim(), true)
}
function updateQuery(key, value, clear = false) {
  clearTimeout(delay)
  if (key !== 'q' && $('q') && $('q').value.trim() !== (query.get('q') || '')) {
    const value = $('q').value.trim()
    if (value) query.set('q', value)
    else query.delete('q')
    clear = true
  }
  if (value) query.set(key, value)
  else query.delete(key)
  if (clear) {
    selected?.clear()
    main.scrollTop = 0
  }
  setURL(url(), null, false)
  results()
}
function columnLabels(guest) {
  return guest
    ? [t('Identifier', 'Identifiant'), t('Phone', 'Téléphone'), students()]
    : [
        t('School ID', 'Matricule'),
        t('Global ID', 'ID global'),
        t('Class', 'Classe'),
        t('Status', 'Statut'),
      ]
}
function check(label, key, checked) {
  return (
    '<label><input type="checkbox" aria-label="' +
    esc(label) +
    '" data-select="' +
    key +
    '" ' +
    (checked ? 'checked' : '') +
    '></label>'
  )
}
function results() {
  const result = filtered(),
    guest = base === guard,
    list = !guest && query.get('view') === 'list'
  const title = guest ? t('Guardian', 'Responsable') : t('Student', 'Élève')
  $('count').textContent = result.length
  const n = ['class', 'status'].filter((k) => query.has(k)).length
  if ($('filterBtn')) {
    $('filterBtn').innerHTML = icon('filter') + (n ? '<span class="bubble">' + n + '</span>' : '')
    $('filterBtn').setAttribute('aria-label', t('Filter', 'Filtrer') + (n ? ', ' + n : ''))
  }
  if (selected) {
    const eligible = new Set(result.map((r) => (guest ? r.gid : r.id)))
    for (const id of selected) if (!eligible.has(id)) selected.delete(id)
  }
  const chosen = selected?.size || 0
  const bar = selected
    ? '<div class="selection"><b aria-live="polite">' +
      chosen +
      t(' selected', chosen === 1 ? ' sélectionné' : ' sélectionnés') +
      '</b><div class="cluster">' +
      btn('clearSelect', t('Clear selection', 'Effacer la sélection')) +
      btn('exitSelect', t('Exit selection', 'Quitter')) +
      '</div></div>'
    : ''
  if (!result.length) {
    $('results').innerHTML =
      bar +
      '<div class="grid empty"><h3>' +
      (!years[scope].length ? yearName() : t('No matches', 'Aucun résultat')) +
      '</h3>' +
      (!years[scope].length
        ? btn('scope', t('Change school', 'Changer d’école'))
        : btn('resetQuery', t('Clear search and filters', 'Effacer la recherche et les filtres'))) +
      '</div>'
    return
  }
  let html =
    '<div role="region" aria-label="' +
    (guest ? adults() : students()) +
    '" tabindex="0" class="grid ' +
    (list ? 'list' : '') +
    '">'
  const cols = columnLabels(guest)
  if (!list)
    html +=
      '<table class="' +
      (guest ? 'guardianTable' : 'studentTable') +
      '"><thead><tr><th>' +
      btn(
        'sort',
        title + icon(!query.has('sort') ? 'sort' : query.get('sortDir') === 'desc' ? 'down' : 'up'),
      ) +
      '</th>' +
      cols.map((c, i) => (hiddenCols.has(i) ? '' : '<th class="col' + i + '">' + c + '</th>')).join('') +
      '<th class="utility">' +
      (selected
        ? check(
            t('Select loaded rows', 'Sélectionner les lignes chargées'),
            'all',
            chosen === result.length,
          )
        : ib('columns', t('Customize', 'Personnaliser'), 'more')) +
      '</th></tr></thead><tbody>'
  for (const row of result) {
    const name = guest ? row.guardian : row.name,
      id = guest ? row.gid : row.id
    const values = guest
      ? [row.gid.toUpperCase(), t('Not provided', 'Non renseigné'), esc(row.name)]
      : [row.code, row.global, row.room, status(row)]
    const href = url(base + '/' + id + (guest ? '' : '/profile'))
    const link =
      '<a data-person="' +
      id +
      '" class="person" href="#' +
      esc(href) +
      '">' +
      portrait(name, row.i) +
      '<span>' +
      esc(name) +
      (list ? '<small>' + values.join(' · ') + '</small>' : '') +
      '</span></a>'
    const control = selected
      ? check(name, id, selected.has(id))
      : guest
        ? ''
        : ib('row-' + id, t('Actions for ', 'Actions pour ') + name, 'more')
    const attrs = 'data-row="' + id + '" class="' + (selected?.has(id) ? 'chosen' : '') + '"'
    html += list
      ? '<div ' + attrs + '>' + link + control + icon('right') + '</div>'
      : '<tr ' +
        attrs +
        '><td>' +
        link +
        '</td>' +
        values.map((v, i) => (hiddenCols.has(i) ? '' : '<td class="num">' + v + '</td>')).join('') +
        '<td class="utility">' +
        control +
        '</td></tr>'
  }
  const x = one('.grid', main)?.scrollLeft || 0
  $('results').innerHTML = bar + html + (list ? '' : '</tbody></table>') + '</div>'
  const all = one('[data-select="all"]')
  if (all) all.indeterminate = chosen > 0 && chosen < result.length
  if (query.has('sort'))
    one('th', main)?.setAttribute('aria-sort', query.get('sortDir') === 'desc' ? 'descending' : 'ascending')
  one('.grid', main).scrollLeft = x
}
function showPop(owner, content) {
  hidePopup()
  popOwner = owner
  popup.innerHTML = content
  popup.showPopover({ source: owner })
  const r = owner.getBoundingClientRect()
  popup.style.left = Math.max(16, r.right - popup.offsetWidth) + 'px'
  popup.style.top = Math.max(16, Math.min(innerHeight - popup.offsetHeight - 16, r.bottom + 4)) + 'px'
  one('button,select,input', popup)?.focus()
}
function hidePopup() {
  if (popup.matches(':popover-open')) popup.hidePopover()
}
function select(label, id, items, current) {
  return (
    '<label>' +
    label +
    '<select id="' +
    id +
    '">' +
    items
      .map(
        ([val, txt]) =>
          '<option value="' +
          esc(val) +
          '" ' +
          (String(val) === String(current) ? 'selected' : '') +
          '>' +
          esc(txt) +
          '</option>',
      )
      .join('') +
    '</select></label>'
  )
}
function filters(owner) {
  const all = ['', t('All', 'Tous')]
  showPop(
    owner,
    '<h3>' +
      t('Filters', 'Filtres') +
      '</h3>' +
      select(
        t('Class', 'Classe'),
        'room',
        [all, ...[...new Set(members().map((r) => r.room))].map((r) => [r, r])],
        query.get('class'),
      ) +
      select(
        t('Status', 'Statut'),
        'status',
        [all, ['active', t('Enrolled', 'Inscrit')], ['pending', t('Pending', 'En attente')]],
        query.get('status'),
      ) +
      btn('reset', t('Reset filters', 'Réinitialiser les filtres')),
  )
  $('room').onchange = (e) => updateQuery('class', e.target.value, true)
  $('status').onchange = (e) => updateQuery('status', e.target.value, true)
}
function showModal(title, content, actions = '', cls = '') {
  hidePopup()
  modal.setAttribute('aria-labelledby', 'modalTitle')
  modal.className = cls
  modal.innerHTML =
    '<div class="bar"><h2 id="modalTitle">' +
    title +
    '</h2>' +
    ib('close', t('Close', 'Fermer'), 'close') +
    '</div>' +
    content +
    (actions ? '<footer>' + actions + '</footer>' : '')
  if (!modal.open) modal.showModal()
  one('[autofocus]', modal)?.focus()
}
const actions = (k, v) => btn('close', t('Cancel', 'Annuler')) + btn(k, v, '', 'class="primary"')
function switcher() {
  const catalog = years[preview]
  const y = select(
    t('Academic year', 'Année scolaire'),
    'year',
    [
      [-1, t('Choose a year', 'Choisir une année')],
      ...catalog.map((v, i) => [i, v + ' · ' + yearState(preview, i)]),
    ],
    yearPreview,
  )
  const choices = select(
    t('School', 'École'),
    'school',
    schools.map((s, i) => [i, s]),
    preview,
  )
  const start = Number(catalog[yearPreview]?.slice(0, 4))
  showModal(
    t('School and academic year', 'École et année scolaire'),
    '<div class="body fields">' +
      choices +
      (catalog.length
        ? y +
          '<p class="subtle">' +
          (!start
            ? ''
            : fr
              ? '1 sept. ' + start + ' – 30 juin ' + (start + 1)
              : '1 Sep ' + start + ' – 30 Jun ' + (start + 1)) +
          '</p>'
        : '<p>' +
          t(
            'This school has no academic year. Year-specific records will stay unavailable.',
            'Cette école n’a pas d’année scolaire. Les données annuelles seront indisponibles.',
          ) +
          '</p>') +
      '</div>',
    actions('apply', t('Apply', 'Appliquer')),
  )
  one('[data-action="apply"]', modal).disabled = !!catalog.length && yearPreview < 0
  $('school').onchange = (e) => {
    preview = +e.target.value
    yearPreview = preview === scope ? year : years[preview].length > 1 ? -1 : 0
    switcher()
    $('school').focus()
  }
  if ($('year'))
    $('year').onchange = (e) => {
      yearPreview = +e.target.value
      switcher()
      $('year').focus()
    }
}
function facts(items) {
  return (
    '<dl>' + items.map(([k, v]) => '<div><dt>' + k + '</dt><dd>' + v + '</dd></div>').join('') + '</dl>'
  )
}
function section(title, body) {
  return '<section><h3>' + title + '</h3>' + body + '</section>'
}
function account(tab = 'profile') {
  const tabs = [
    ['profile', t('Profile', 'Profil')],
    ['notifications', 'Notifications'],
    ['security', t('Security', 'Sécurité')],
  ]
  const strip =
    '<div class="tabs" role="tablist">' +
    tabs
      .map(([id, name]) =>
        btn(
          'account-' + id,
          name,
          '',
          'id="tab-' +
            id +
            '" role="tab" aria-selected="' +
            (tab === id) +
            '" tabindex="' +
            (tab === id ? 0 : -1) +
            '" aria-controls="personal"',
        ),
      )
      .join('') +
    '</div>'
  const info =
    tab === 'profile'
      ? [
          [t('Name', 'Nom'), 'Kady Touré'],
          [t('Role', 'Rôle'), t('Registrar', 'Scolarité')],
          [t('Department', 'Service'), t('Administration', 'Administration')],
        ]
      : tab === 'notifications'
        ? [[t('Destination', 'Destination'), t('School email', 'Courriel de l’école')]]
        : [[t('Current session', 'Session actuelle'), t('Example account', 'Compte fictif')]]
  showModal(
    t('My account', 'Mon compte'),
    strip +
      '<div id="personal" class="body" role="tabpanel" aria-labelledby="tab-' +
      tab +
      '"><h3 tabindex="-1">' +
      tabs.find((a) => a[0] === tab)[1] +
      '</h3><br>' +
      facts(info) +
      '</div>',
    '',
    'accountPanel',
  )
  one('h3', modal).focus()
  one('.tabs', modal).onkeydown = (e) => {
    const i = tabs.findIndex((a) => a[0] === tab)
    const j = { ArrowRight: (i + 1) % 3, ArrowLeft: (i + 2) % 3, Home: 0, End: 2 }[e.key]
    if (j !== undefined) {
      e.preventDefault()
      account(tabs[j][0])
      $('tab-' + tabs[j][0]).focus()
    }
  }
}
function inspect(tab) {
  const row = person,
    name = guardian ? row.guardian : row.name
  const back = origin?.previous ? ib('back', t('Back', 'Retour'), 'back') : ''
  const title =
    '<div class="bar"><div class="cluster">' +
    back +
    '<b>' +
    (guardian ? t('Guardian', 'Responsable') : t('Student', 'Élève')) +
    '</b></div>' +
    ib('exit', t('Close', 'Fermer'), 'close') +
    '</div>'
  const intro =
    '<div class="id">' +
    portrait(name, row.i, true) +
    '<div><h2 id="personName" tabindex="-1">' +
    esc(name) +
    '</h2><p>' +
    (guardian
      ? row.gid.toUpperCase()
      : row.code + ' · ' + row.global + ' · ' + row.room + ' · ' + yearName()) +
    '</p></div>' +
    (guardian
      ? ''
      : status(row) + btn('edit', t('Edit profile', 'Modifier le profil'), 'edit', 'class="secondary"')) +
    '</div>'
  const tabs = guardian
    ? ''
    : '<div class="tabs">' +
      ['profile', 'enrollments']
        .map(
          (v, i) =>
            '<a data-tab="' +
            v +
            '" href="#' +
            esc(url(root + '/' + row.id + '/' + v)) +
            '" ' +
            (tab === v ? 'aria-current="page"' : '') +
            '>' +
            (i ? t('Enrollment', 'Inscription') : t('Profile', 'Profil')) +
            '</a>',
        )
        .join('') +
      '</div>'
  const related = (id, n, path) =>
    '<a id="related" class="person link" href="#' +
    esc(path) +
    '">' +
    portrait(n, row.i) +
    esc(n) +
    icon('right') +
    '</a>'
  const body = guardian
    ? section(
        'Contact',
        facts([
          [t('Name', 'Nom'), esc(name)],
          [t('Phone', 'Téléphone'), t('Not provided', 'Non renseigné')],
        ]),
      ) + section(students(), related(row.id, row.name, root + '/' + row.id + '/profile'))
    : tab === 'enrollments'
      ? section(
          t('Academic year', 'Année scolaire'),
          facts([
            [t('Year', 'Année'), yearName()],
            [t('Class', 'Classe'), row.room],
            [t('Status', 'Statut'), status(row)],
          ]),
        )
      : section(
          t('Personal details', 'Informations personnelles'),
          facts([
            [t('Name', 'Nom'), esc(row.name)],
            [t('School', 'École'), schools[scope]],
            [t('Class', 'Classe'), row.room],
            [t('School ID', 'Matricule'), row.code],
          ]),
        ) + section(adults(), related(row.gid, row.guardian, guard + '/' + row.gid))
  detail.innerHTML = title + intro + tabs + '<div class="body">' + body + '</div>'
  if (!detail.open) detail.showModal()
  fitDrawer()
  $('personName').focus({ preventScroll: true })
}
function fitDrawer() {
  if (!detail.open) return
  const header = one('.bar', detail),
    body = one('.body', detail)
  const controls = [...detail.querySelectorAll('.id,.tabs')]
  const h = controls.reduce((n, el) => n + el.offsetHeight, header.offsetHeight)
  const inside = body.contains(controls[0])
  const move = h + 80 > detail.clientHeight
  if (inside === move) return
  const focus = document.activeElement
  if (move) body.prepend(...controls)
  else header.after(...controls)
  if (controls.some((el) => el.contains(focus))) focus.focus({ preventScroll: true })
}
function edit() {
  saveName = person.name
  dirty = false
  const label = t('Full name', 'Nom complet')
  showModal(
    t('Edit profile', 'Modifier le profil'),
    '<div class="body fields"><p class="subtle">' +
      esc(person.name) +
      ' · ' +
      person.code +
      '</p><label>' +
      label +
      '<input id="name" required maxlength="70" autocomplete="off" autofocus value="' +
      esc(person.name) +
      '"></label><p class="caption">' +
      t(
        'Preview only. Changes stay in this example.',
        'Aperçu uniquement. Les modifications restent dans cet exemple.',
      ) +
      '</p></div>',
    actions('save', t('Save changes', 'Enregistrer')),
    'wide',
  )
  $('name').oninput = (e) => {
    dirty = e.target.value !== saveName
    e.target.setCustomValidity('')
  }
  $('name').onkeydown = (e) => {
    if (e.key === 'Enter' && !e.isComposing) {
      e.preventDefault()
      save()
    }
  }
}
function save() {
  const field = $('name')
  if (!field.value.trim()) field.setCustomValidity(t('Enter a name.', 'Saisissez un nom.'))
  if (!field.reportValidity()) return
  person.name = field.value.trim()
  saved = true
  dirty = false
  closeModal()
}
function afterEdit() {
  one('[data-action="edit"]', detail)?.focus()
  if (!saved) return
  saved = false
  one('.body', detail).insertAdjacentHTML(
    'afterbegin',
    '<p class="saved" role="status">' +
      t('Profile saved in this preview.', 'Profil enregistré dans cet aperçu.') +
      '</p>',
  )
}
function closeModal() {
  if ($('discard')) {
    keep()
    return
  }
  if (dirty) {
    for (const child of modal.children) child.hidden = true
    modal.insertAdjacentHTML(
      'beforeend',
      '<div id="discard"><div class="body fields"><h2 id="discardTitle">' +
        t('Discard changes?', 'Ignorer les modifications ?') +
        '</h2><p>' +
        t('Unsaved changes to ', 'Les modifications du profil de ') +
        esc(saveName) +
        t(' will be lost.', ' seront perdues.') +
        '</p></div><footer>' +
        btn('keep', t('Keep editing', 'Continuer la modification')) +
        btn('discard', t('Discard changes', 'Ignorer les modifications'), '', 'class="danger"') +
        '</footer></div>',
    )
    modal.setAttribute('aria-labelledby', 'discardTitle')
    one('[data-action="keep"]', modal).focus()
    return
  }
  modal.close()
  modal.setAttribute('aria-labelledby', 'modalTitle')
  if ($('name')) {
    if (origin?.editor) {
      history.back()
      return
    }
    const p = new URLSearchParams(route.split('?')[1])
    p.delete('modal')
    nav(url(route.split('?')[0], p), origin, false)
    afterEdit()
  }
}
function keep() {
  pendingBack = false
  $('discard').remove()
  modal.setAttribute('aria-labelledby', 'modalTitle')
  for (const child of modal.children) child.hidden = false
  $('name').focus()
}
function openEditor() {
  const profile = root + '/' + person.id + '/profile'
  if (route.split('?')[0] !== profile) nav(url(profile), origin, false)
  const p = new URLSearchParams(query)
  p.set('modal', 'edit-profile')
  setURL(url(profile, p), { ...origin, editor: true })
  edit()
}
function restoreAnchor(owner) {
  const anchor = owner && one('[data-person="' + owner.id + '"]', main)
  main.scrollTop = owner?.top || 0
  if (one('.grid', main)) one('.grid', main).scrollLeft = owner?.x || 0
  if (anchor) anchor.focus({ preventScroll: true })
  else main.focus()
}
function exit(back = false) {
  if (returning) return
  returning = true
  const go = () => {
    if (!back && origin?.direct) {
      nav(origin.list, null, false)
      main.focus()
    } else if (origin?.depth) {
      history.go(back && origin.previous ? origin.previous.depth - origin.depth : -origin.depth)
    } else {
      nav(guardian ? guard : root, null, false)
      main.focus()
    }
  }
  if (back || reduceMotion.matches) {
    go()
    return
  }
  detail.classList.add('closing')
  const end = detail.getAnimations().find((a) => a.animationName === 'closeDrawer')
  if (end) end.finished.then(go, () => {})
  else go()
}
function render() {
  returning = false
  detail.classList.remove('closing')
  hidePopup()
  const [path, search] = route.split('?')
  const parts = path.split('/'),
    id = parts[3]
  const oldBase = base
  guardian = path.startsWith(guard + '/')
  person = members().find((r) => (guardian ? r.gid : r.id) === id)
  if (!person) origin = null
  const owner = origin?.list?.split('?')[0] || path
  base = owner.startsWith(guard) ? guard : owner === '/dashboard' ? owner : root
  query = new URLSearchParams(origin?.list?.split('?')[1] ?? search)
  query.delete('modal')
  if (base !== oldBase) {
    hiddenCols.clear()
    selected = null
    main.scrollTop = 0
  }
  if (modal.open) modal.close()
  if (!person && detail.open) detail.close()
  chrome()
  directory()
  if (person) {
    const current = origin?.id || id
    const item = one('[data-person="' + current + '"]', main)
    item?.setAttribute('aria-current', 'true')
    item?.closest('[data-row]').classList.add('open')
    inspect(parts[4] === 'enrollments' ? 'enrollments' : 'profile')
    if (!guardian && new URLSearchParams(search).get('modal') === 'edit-profile') edit()
  } else if (id) {
    setURL(base, null, false)
    announce(t('Record unavailable in this school.', 'Fiche indisponible dans cette école.'))
  }
}

function refocus(key, parent = document) {
  one('[data-action="' + key + '"]', parent)?.focus()
}
function fromList(id) {
  return { list: url(), id, top: main.scrollTop, x: one('.grid', main)?.scrollLeft || 0, depth: 1 }
}
function follow(link) {
  if (link.id === 'skip') {
    main.focus()
    return
  }
  if (link.dataset.person) {
    commitSearch()
    const id = link.dataset.person
    const actual = one('[data-person="' + id + '"]', main)
    if (actual) nav(actual.hash.slice(1), fromList(id))
    else $('q').focus()
  } else if (link.id === 'related') {
    const next = origin || { list: base, id: guardian ? person.gid : person.id, depth: 0, direct: true }
    nav(link.hash.slice(1), {
      ...next,
      depth: next.depth + 1,
      previous: { path: route, depth: next.depth },
    })
  } else if (link.dataset.tab) {
    if (link.hash.slice(1) === route) return
    nav(link.hash.slice(1), origin?.depth ? { ...origin, depth: origin.depth + 1 } : null, true)
    one('[data-tab="' + link.dataset.tab + '"]', detail)?.focus()
  } else {
    nav(link.hash.slice(1))
    main.focus()
  }
}
function collectionMenu(owner) {
  const selecting = selected !== null,
    asList = query.get('view') === 'list'
  const selection = selecting
    ? btn('exitSelect', t('Exit selection', 'Quitter la sélection'))
    : btn('select', t('Select rows', 'Sélectionner des lignes'))
  const view =
    base === guard
      ? ''
      : btn(
          'view',
          asList ? t('View as table', 'Afficher le tableau') : t('View as list', 'Afficher la liste'),
        )
  const desc = query.has('sort') && query.get('sortDir') !== 'desc'
  showPop(
    owner,
    selection +
      view +
      btn('sort', desc ? t('Name, Z to A', 'Nom, Z à A') : t('Name, A to Z', 'Nom, A à Z')),
  )
}
function columns(owner) {
  const labels = columnLabels(base === guard)
  const boxes = labels.map(
    (v, i) =>
      '<label><input type="checkbox" data-column="' +
      i +
      '" ' +
      (hiddenCols.has(i) ? '' : 'checked') +
      '>' +
      v +
      '</label>',
  )
  const heading = t('Columns', 'Colonnes')
  showPop(
    owner,
    '<h3>' +
      heading +
      '</h3><label>' +
      t('Search columns', 'Rechercher une colonne') +
      '<input id="findCol"></label>' +
      '<p class="caption">' +
      t('Name · Required', 'Nom · Obligatoire') +
      '</p><p class="caption">' +
      t('Identifiers', 'Identifiants') +
      '</p>' +
      boxes.slice(0, base === guard ? 1 : 2).join('') +
      '<p class="caption">' +
      (base === guard ? t('Contact and links', 'Contact et relations') : t('Enrollment', 'Inscription')) +
      '</p>' +
      boxes.slice(base === guard ? 1 : 2).join('') +
      '<p id="noCol" class="caption" hidden>' +
      t('No matches', 'Aucun résultat') +
      '</p>' +
      btn('showColumns', t('Show all available', 'Tout afficher')) +
      btn('defaults', t('Reset to defaults', 'Valeurs par défaut')),
  )
  $('findCol').oninput = (e) => {
    let visible = 0
    for (const el of popup.querySelectorAll('[data-column]')) {
      el.parentNode.hidden = !el.parentNode.textContent
        .toLowerCase()
        .includes(e.target.value.trim().toLowerCase())
      if (!el.parentNode.hidden) visible++
    }
    $('noCol').hidden = !!visible
  }
}
function applyScope() {
  modal.close()
  if (scope === preview && year === yearPreview) return
  scope = preview
  year = yearPreview
  generation++
  selected = null
  hiddenCols.clear()
  nav(base, null, false)
  main.scrollTop = 0
  main.focus()
  announce(schools[scope] + ' · ' + yearName())
}
function reference() {
  const article = $($('chapter').value)
  for (const a of manual.querySelectorAll('article')) a.hidden = a !== article
  const headings = [article, ...article.querySelectorAll('h2,h3')]
  $('jump').replaceChildren(...headings.map((h, i) => new Option(i ? h.textContent : 'Introduction', i)))
  $('jump').onchange = (e) => headings[e.target.value]?.scrollIntoView({ block: 'start' })
  $('reading').scrollTop = 0
}
$('chapter').onchange = reference
document.addEventListener('click', (e) => {
  const link = e.target.closest('a[href^="#"]')
  if (link && !e.metaKey && !e.ctrlKey && !e.shiftKey && !e.altKey) {
    e.preventDefault()
    follow(link)
    return
  }
  const b = e.target.closest('[data-action]')
  if (!b) return
  const k = b.dataset.action
  if (popup.matches(':popover-open') && b === popOwner) {
    hidePopup()
    return
  }
  switch (k) {
    case 'mobile':
      mobile.showModal()
      break
    case 'closeNav':
      mobile.close()
      break
    case 'pin':
      fold = !fold
      chrome()
      if (fold) {
        main.focus()
        $('sidebar').classList.add('shut')
      } else refocus(k, $('sidebar'))
      break
    case 'school':
      expanded = !expanded
      chrome()
      refocus(k, mobile.open ? mobile : $('sidebar'))
      break
    case 'scope':
      preview = scope
      yearPreview = year
      switcher()
      break
    case 'apply':
      applyScope()
      break
    case 'manual':
      manual.showModal()
      reference()
      break
    case 'closeManual':
      manual.close()
      break
    case 'language':
      showPop(b, btn('en', '🇬🇧 English', fr ? '' : 'check') + btn('fr', '🇫🇷 Français', fr ? 'check' : ''))
      break
    case 'en':
    case 'fr':
      hidePopup()
      if ($('q')) commitSearch()
      fr = k === 'fr'
      chrome()
      directory()
      refocus('language')
      break
    case 'account':
      account()
      break
    case 'filters':
      filters(b)
      break
    case 'reset':
      query.delete('class')
      updateQuery('status', '', true)
      $('room').value = ''
      $('status').value = ''
      break
    case 'resetQuery':
      selected?.clear()
      nav(base, null, false)
      $('q').focus()
      break
    case 'menu':
      collectionMenu(b)
      break
    case 'sort': {
      const trigger = popup.contains(b) ? 'menu' : 'sort'
      hidePopup()
      const desc = query.has('sort') && query.get('sortDir') !== 'desc'
      query.set('sort', 'name')
      updateQuery('sortDir', desc ? 'desc' : 'asc')
      refocus(trigger, main)
      break
    }
    case 'view':
      hidePopup()
      updateQuery('view', query.get('view') === 'list' ? '' : 'list')
      refocus('menu')
      break
    case 'select':
    case 'clearSelect':
    case 'exitSelect':
      hidePopup()
      selected = k === 'exitSelect' ? null : new Set()
      results()
      refocus(selected ? 'clearSelect' : 'menu', main)
      break
    case 'columns':
      columns(b)
      break
    case 'defaults':
    case 'showColumns':
      hiddenCols.clear()
      results()
      hidePopup()
      refocus('columns', main)
      break
    case 'edit':
      openEditor()
      break
    case 'back':
      exit(true)
      break
    case 'exit':
      exit()
      break
    case 'close':
      closeModal()
      break
    case 'save':
      save()
      break
    case 'keep':
      keep()
      break
    case 'discard':
      dirty = false
      $('discard').remove()
      if (pendingBack) {
        pendingBack = false
        modal.close()
        history.back()
      } else closeModal()
      break
    default:
      if (k.startsWith('account-')) account(k.slice(8))
      if (k.startsWith('row-'))
        showPop(b, btn('modify-' + k.slice(4), t('Edit profile', 'Modifier le profil'), 'edit'))
      if (k.startsWith('modify-')) {
        const id = k.slice(7)
        commitSearch()
        if (!one('[data-person="' + id + '"]', main)) {
          hidePopup()
          $('q').focus()
          return
        }
        nav(url(root + '/' + id + '/profile'), fromList(id))
        openEditor()
      }
  }
})
document.addEventListener('change', (e) => {
  const el = e.target,
    key = el.dataset.select
  if (key && selected) {
    const ids = key === 'all' ? filtered().map((r) => (base === guard ? r.gid : r.id)) : [key]
    for (const id of ids) el.checked ? selected.add(id) : selected.delete(id)
    results()
    one('[data-select="' + key + '"]', main)?.focus({ preventScroll: true })
  }
  if (el.dataset.column !== undefined) {
    const id = +el.dataset.column
    if (el.checked) hiddenCols.delete(id)
    else hiddenCols.add(id)
    results()
  }
})
function dismiss(dialog) {
  if (dialog === modal) closeModal()
  else if (dialog === detail) exit()
  else dialog.close()
}
for (const d of [manual, mobile, modal, detail]) {
  d.oncancel = (e) => {
    e.preventDefault()
    dismiss(d)
  }
  d.addEventListener('click', (e) => {
    if (e.target !== d) return
    const r = d.getBoundingClientRect()
    if (e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom) dismiss(d)
  })
}
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && popup.matches(':popover-open')) {
    e.preventDefault()
    hidePopup()
    if (popOwner?.isConnected) popOwner.focus()
    else refocus('columns', main)
  } else if (e.key === 'Escape' && fold && $('sidebar').contains(e.target)) main.focus()
  else if (popup.contains(e.target) && e.target.matches('button')) {
    const items = [...popup.querySelectorAll('button')],
      i = items.indexOf(e.target)
    const j = {
      ArrowDown: (i + 1) % items.length,
      ArrowUp: (i - 1 + items.length) % items.length,
      Home: 0,
      End: items.length - 1,
    }[e.key]
    if (j !== undefined) {
      e.preventDefault()
      items[j].focus()
    }
  }
})
$('sidebar').onpointerleave = () => $('sidebar').classList.remove('shut')
$('sidebar').onfocusin = () => $('sidebar').classList.remove('shut')
desktop.onchange = () => {
  if (mobile.open && desktop.matches) {
    mobile.close()
    if (!modal.open) refocus('scope', $('sidebar'))
  }
  if (!$('sidebar').contains(document.activeElement) && !main.contains(document.activeElement)) return
  if (!desktop.matches && $('sidebar').contains(document.activeElement)) $('openNav').focus()
}
window.addEventListener('resize', () => {
  hidePopup()
  fitDrawer()
})
window.addEventListener('popstate', (e) => {
  if (dirty) {
    setURL(route, origin)
    pendingBack = true
    if (!$('discard')) closeModal()
    return
  }
  const last = origin
  const state = e.state
  const same = state?.session === session && state.generation === generation
  if (mobile.open) mobile.close()
  if (manual.open) manual.close()
  route = state?.session === session && !same ? base : location.hash.slice(1) || root
  origin = same ? state.owner : null
  if (!same) setURL(route, null, false)
  render()
  if (last?.editor && person && !modal.open) afterEdit()
  else if (last?.list === route) restoreAnchor(last)
  else if (last?.previous?.path === route) $('related')?.focus()
})
setURL(location.hash.slice(1) || root, null, false)
render()
