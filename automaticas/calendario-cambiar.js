// calendario-cambiar.js — mueve o crea UN evento del Calendario de Apple. Lo llama cambios.py, siempre después de su «Sí».
//
//   mover  "AAAA-MM-DD HH:MM" "Título" "AAAA-MM-DD HH:MM"         el que empieza ahí con ese título → a la hora nueva, durando lo mismo
//   crear  "AAAA-MM-DD HH:MM" MINUTOS "Título" "Calendario"
//   quitar "AAAA-MM-DD HH:MM" "Título"                            solo para deshacer lo que se acaba de crear
//
// Si no hay exactamente uno, o se repite, no toca nada. Al acabar lo vuelve a leer y dice lo que ha quedado: {"ok", "info"}.
// Con URSA_APPLE_SOLO en el entorno (las pruebas), solo toca lo que lleve ese texto en el título.
ObjC.import('EventKit');
ObjC.import('stdlib');
const pad = n => String(n).padStart(2, '0');
const ns = d => $.NSDate.dateWithTimeIntervalSince1970(d.getTime() / 1000);
const js = d => new Date(d.timeIntervalSince1970 * 1000);
const fmt = d => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
const lee = s => { const [f, h] = s.split(' '), [y, m, d] = f.split('-').map(Number), [a, b] = h.split(':').map(Number); return new Date(y, m - 1, d, a, b); };
const sale = (ok, info) => JSON.stringify({ ok, info });

function busca(store, ini, titulo) {
  const evs = store.eventsMatchingPredicate(store.predicateForEventsWithStartDateEndDateCalendars(ns(ini), ns(new Date(ini.getTime() + 60000)), $()));
  const out = [];
  for (let i = 0; i < Number(evs.count); i++) {
    const e = evs.objectAtIndex(i);
    if (!e.allDay && fmt(js(e.startDate)) === fmt(ini) && e.title.js === titulo) out.push(e);
  }
  return out;
}

function run(argv) {
  const [que, cuando, ...r] = argv, store = $.EKEventStore.alloc.init, ini = lee(cuando);
  const solo = $.NSProcessInfo.processInfo.environment.objectForKey('URSA_APPLE_SOLO'), marca = solo.isNil() ? '' : solo.js;
  const titulo = que === 'crear' ? r[1] : r[0];
  if (marca && !titulo.includes(marca)) return sale(false, 'in tests I only touch test things');

  if (que === 'crear') {
    const cals = store.calendarsForEntityType($.EKEntityTypeEvent);
    let cal = null;
    for (let i = 0; i < Number(cals.count); i++) if (cals.objectAtIndex(i).title.js === r[2]) cal = cals.objectAtIndex(i);
    if (!cal) return sale(false, `I can’t find the calendar ${r[2]}`);
    if (busca(store, ini, titulo).length) return sale(false, 'there’s already one just like it at that time');
    const e = $.EKEvent.eventWithEventStore(store);
    e.calendar = cal; e.title = titulo; e.startDate = ns(ini); e.endDate = ns(new Date(ini.getTime() + Number(r[0]) * 60000));
    if (!store.saveEventSpanCommitError(e, $.EKSpanThisEvent, true, $())) return sale(false, 'the Calendar didn’t let me');
    return busca($.EKEventStore.alloc.init, ini, titulo).length === 1 ? sale(true, cuando) : sale(false, 'I created it, but I can’t find it when I look');
  }

  const hay = busca(store, ini, titulo);
  if (hay.length !== 1) return sale(false, hay.length ? 'there are two the same at that time' : 'it isn’t where it was any more');
  const e = hay[0];
  if (e.hasRecurrenceRules) return sale(false, 'it’s one that repeats');
  if (que === 'quitar') return store.removeEventSpanCommitError(e, $.EKSpanThisEvent, true, $()) ? sale(true, cuando) : sale(false, 'the Calendar didn’t let me');
  if (que !== 'mover') return sale(false, 'I don’t know how to do that');
  const nuevo = lee(r[1]), dura = js(e.endDate).getTime() - ini.getTime();
  e.startDate = ns(nuevo); e.endDate = ns(new Date(nuevo.getTime() + dura));
  if (!store.saveEventSpanCommitError(e, $.EKSpanThisEvent, true, $())) return sale(false, 'the Calendar didn’t let me');
  const ya = busca($.EKEventStore.alloc.init, nuevo, titulo);
  return ya.length === 1 && js(ya[0].endDate).getTime() - nuevo.getTime() === dura ? sale(true, r[1]) : sale(false, 'I moved it, but it doesn’t add up when I look');
}
