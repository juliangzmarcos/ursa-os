// Recordatorios de Apple (iCloud), vía EventKit.
//
// Uso:
//   osascript -l JavaScript recordatorios.js [dias]                          (por defecto 7)
//   osascript -l JavaScript recordatorios.js crear "<Lista>" "<Título>" "AAAA-MM-DD [HH:MM]"
//   osascript -l JavaScript recordatorios.js completar "<trozo del título>" [AAAA-MM-DD]
//   osascript -l JavaScript recordatorios.js borrar "<trozo del título>" [AAAA-MM-DD]
//   osascript -l JavaScript recordatorios.js reabrir "<trozo del título>"
//   osascript -l JavaScript recordatorios.js sinfecha      ← los pendientes sin fecha, con título
//   osascript -l JavaScript recordatorios.js soloalahora   ← quita los avisos previos a la fecha
//   osascript -l JavaScript recordatorios.js repetidos [borrar]  ← copias exactas; con borrar, deja una
//
// listar    → vencidos + los que vencen en los próximos N días, de todas las listas, y cuántos
//             no tienen fecha. Probado el 13 sep 2026.
// crear     → con la fecha y UN aviso, a la hora (sin hora: sin aviso). Lista: la que
//             se diga. ⚠️ Nada de aviso el día antes: la app de Recordatorios toma
//             el primer aviso como la fecha y el recordatorio sale en «Hoy» un día antes (14 sep).
//             Si algo necesita aviso previo, va como recordatorio aparte con su propia fecha.
// soloalahora → a todos los pendientes les quita los avisos anteriores a su fecha y deja el de
//             la hora. Arreglo del 14 sep para los creados con el aviso del día antes.
// completar → marca hecho el ÚNICO pendiente cuyo título contenga ese texto. Si hay 0 o varios,
//             no toca nada y los enumera. Ojo: en uno que se repite, sale el siguiente.
//             Con fecha, solo cuenta el de ese día (19 oct: 4 «Cierre del día» iguales de UrsaOS).
// borrar    → elimina el ÚNICO pendiente que case, con su repetición. Para lo descartado o lo
//             que se repite y ya no hace falta; lo hecho se completa.
// reabrir   → vuelve a dejar pendiente el ÚNICO completado que case: deshace un completar
//             sin perder la fecha ni los avisos originales.
// crear y completar están probados (13 sep); borrar, la primera vez, verifica con listar.
//
// Trampas del puente JXA:
//   - Application("Reminders") devuelve 0 listas EN SILENCIO: por eso se usa EventKit.
//   - El resultado llega asíncrono: hay que bombear el runloop, con límite de vueltas.
//   - predicateForIncompleteReminders… no existe en JXA: se leen todos y se filtra a mano.

ObjC.import('EventKit');

const pad = n => String(n).padStart(2, '0');
const ns = d => $.NSDate.dateWithTimeIntervalSince1970(d.getTime() / 1000);

function todos(store) {
  const pred = store.predicateForRemindersInCalendars(store.calendarsForEntityType($.EKEntityTypeReminder));
  let res = null;
  store.fetchRemindersMatchingPredicateCompletion(pred, function (r) { res = r; });
  for (let i = 0; res === null && i < 400; i++) {
    $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.05));
  }
  if (res === null) return null;
  const out = [];
  for (let i = 0; i < Number(res.count); i++) out.push(res.objectAtIndex(i));
  return out;
}

function listar(store, dias) {
  const rems = todos(store);
  if (rems === null) return 'ERROR: Recordatorios no ha respondido';
  const hoy = new Date(); hoy.setHours(0, 0, 0, 0);
  const limite = new Date(hoy.getTime() + dias * 86400000);
  const lineas = [];
  let sinFecha = 0;
  for (const r of rems) {
    if (r.completed) continue;
    const c = r.dueDateComponents;
    if (!c || c.isNil()) { sinFecha++; continue; }
    const y = Number(c.year), m = Number(c.month), d = Number(c.day);
    if (y > 9999) { sinFecha++; continue; }
    const f = new Date(y, m - 1, d);
    if (f > limite) continue;
    const h = Number(c.hour);
    const hora = h >= 0 && h < 24 ? `${pad(h)}:${pad(Number(c.minute))}` : '—';
    const marca = f < hoy ? '⚠ vencido' : '';
    lineas.push(`${y}-${pad(m)}-${pad(d)} ${hora} | ${r.calendar.title.js} | ${r.title.js} ${marca}`.trim());
  }
  lineas.sort();
  lineas.push(`(sin fecha: ${sinFecha})`);
  return lineas.join('\n');
}

// listar solo los cuenta; esto dice cuáles son.
function sinFecha(store) {
  const rems = todos(store);
  if (rems === null) return 'ERROR: Recordatorios no ha respondido';
  const out = rems.filter(r => {
    if (r.completed) return false;
    const c = r.dueDateComponents;
    return !c || c.isNil() || Number(c.year) > 9999;
  }).map(r => `— | ${r.calendar.title.js} | ${r.title.js}`);
  return out.join('\n') || '(ninguno sin fecha)';
}

function crear(store, lista, titulo, cuando) {
  const cals = store.calendarsForEntityType($.EKEntityTypeReminder);
  let cal = null;
  for (let i = 0; i < Number(cals.count); i++) {
    if (cals.objectAtIndex(i).title.js === lista) cal = cals.objectAtIndex(i);
  }
  if (!cal) return `ERROR: no existe la lista "${lista}"`;
  if (!titulo || !cuando) return 'ERROR: faltan el título o la fecha';

  const [f, h] = cuando.split(' ');
  const [y, m, d] = f.split('-').map(Number);
  const r = $.EKReminder.reminderWithEventStore(store);
  r.calendar = cal;
  r.title = titulo;
  const c = $.NSDateComponents.alloc.init;
  c.year = y; c.month = m; c.day = d;
  if (h) { const [hh, mm] = h.split(':').map(Number); c.hour = hh; c.minute = mm; }
  r.dueDateComponents = c;
  if (h) { const [hh, mm] = h.split(':').map(Number); r.addAlarm($.EKAlarm.alarmWithAbsoluteDate(ns(new Date(y, m - 1, d, hh, mm)))); }
  const ok = store.saveReminderCommitError(r, true, $());
  return ok ? `Creado en ${lista}: ${titulo} · ${cuando}` : 'ERROR al guardar el recordatorio';
}

// El ÚNICO recordatorio pendiente (o completado, si hechos) cuyo título contenga el texto,
// o un mensaje de error (string).
function diaDe(r, conHora = false) {
  const c = r.dueDateComponents;
  if (!c || c.isNil() || Number(c.year) > 9999) return '';
  const d = `${Number(c.year)}-${pad(Number(c.month))}-${pad(Number(c.day))}`;
  if (!conHora) return d;
  return Number(c.hour) > 23 ? `${d} --:--` : `${d} ${pad(Number(c.hour))}:${pad(Number(c.minute))}`;
}

function unico(store, texto, hechos = false, dia = '') {
  const rems = todos(store);
  if (rems === null) return 'ERROR: Recordatorios no ha respondido';
  const t = (texto || '').toLowerCase();
  const hits = rems.filter(r => !!r.completed === hechos && r.title.js.toLowerCase().includes(t) &&
    (!dia || diaDe(r, dia.length > 10) === dia)); // dia: AAAA-MM-DD o AAAA-MM-DD HH:MM
  if (hits.length !== 1) {
    return `ERROR: ${hits.length} ${hechos ? 'completados' : 'pendientes'} contienen "${texto}"; no toco nada` +
      hits.map(r => `\n  ${r.calendar.title.js} | ${r.title.js}`).join('') +
      (hits.length > 1 ? '\n  (si son copias exactas: recordatorios.js repetidos borrar)' : '');
  }
  return hits[0];
}

function completar(store, texto, dia) {
  const r = unico(store, texto, false, dia || '');
  if (typeof r === 'string') return r;
  r.completed = true;
  const ok = store.saveReminderCommitError(r, true, $());
  return ok ? `Hecho: ${r.title.js}` : 'ERROR al guardar';
}

function borrar(store, texto, dia) {
  const r = unico(store, texto, false, dia || '');
  if (typeof r === 'string') return r;
  const desc = `${r.calendar.title.js} | ${r.title.js}`;
  const ok = store.removeReminderCommitError(r, true, $());
  return ok ? `Borrado: ${desc}` : 'ERROR al borrar';
}

function soloALaHora(store) {
  const rems = todos(store);
  if (rems === null) return 'ERROR: Recordatorios no ha respondido';
  const out = [];
  for (const r of rems) {
    if (r.completed) continue;
    const c = r.dueDateComponents;
    if (!c || c.isNil() || Number(c.year) > 9999) continue;
    const h = Number(c.hour);
    const conHora = h >= 0 && h < 24;
    const fecha = new Date(Number(c.year), Number(c.month) - 1, Number(c.day),
      conHora ? h : 0, conHora ? Number(c.minute) : 0);
    const alarmas = r.alarms;
    if (!alarmas || alarmas.isNil()) continue;
    const previas = [];
    for (let i = 0; i < Number(alarmas.count); i++) {
      const a = alarmas.objectAtIndex(i);
      const ad = a.absoluteDate;
      if (ad && !ad.isNil() && ad.timeIntervalSince1970 * 1000 < fecha.getTime()) previas.push(a);
    }
    if (!previas.length) continue;
    previas.forEach(a => r.removeAlarm(a));
    const ok = store.saveReminderCommitError(r, true, $());
    out.push(`${ok ? 'Arreglado' : 'ERROR'} (−${previas.length} aviso previo): ${r.title.js}`);
  }
  return out.join('\n') || 'Ningún aviso previo que quitar';
}

function reabrir(store, texto) {
  const r = unico(store, texto, true);
  if (typeof r === 'string') return r;
  r.completed = false;
  const ok = store.saveReminderCommitError(r, true, $());
  return ok ? `Reabierto: ${r.title.js}` : 'ERROR al guardar';
}

// Pendientes repetidos: misma lista, título, fecha y notas. Sin 'borrar' solo los enseña; con
// 'borrar' deja uno de cada grupo y quita el resto. Nace el 28 sep 2026: al restaurar una
// conversación, lo que Claude ya había creado en Apple se queda, y al rehacerlo sale dos veces.
function repetidos(store, modo) {
  const rems = todos(store);
  if (rems === null) return 'ERROR: Recordatorios no ha respondido';
  const grupos = {};
  for (const r of rems) {
    if (r.completed) continue;
    const c = r.dueDateComponents;
    const f = (!c || c.isNil()) ? 'sin fecha' : [c.year, c.month, c.day, c.hour, c.minute].map(Number).join('-');
    const k = [r.calendar.title.js, r.title.js, f, ObjC.unwrap(r.notes) || ''].join('|');
    (grupos[k] = grupos[k] || []).push(r);
  }
  const out = [];
  for (const k in grupos) {
    const g = grupos[k];
    if (g.length < 2) continue;
    const desc = `${g[0].calendar.title.js} | ${g[0].title.js}`;
    if (modo !== 'borrar') { out.push(`${g.length} copias: ${desc}`); continue; }
    let n = 0;
    for (const r of g.slice(1)) if (store.removeReminderCommitError(r, true, $())) n++;
    out.push(`${g.length} copias, borradas ${n}, queda 1: ${desc}`);
  }
  return out.length ? out.join('\n') : 'Sin repetidos';
}

function run(argv) {
  const store = $.EKEventStore.alloc.init;
  if (argv[0] === 'crear') return crear(store, argv[1], argv[2], argv[3]);
  if (argv[0] === 'completar') return completar(store, argv[1], argv[2]);
  if (argv[0] === 'borrar') return borrar(store, argv[1], argv[2]);
  if (argv[0] === 'reabrir') return reabrir(store, argv[1]);
  if (argv[0] === 'sinfecha') return sinFecha(store);
  if (argv[0] === 'soloalahora') return soloALaHora(store);
  if (argv[0] === 'repetidos') return repetidos(store, argv[1]);
  return listar(store, Number(argv[0] || 7));
}
