// calendario.js — lee los eventos del Calendario de Apple y los devuelve en JSON.
//
// SOLO LEE: no crea, no cambia y no borra nada (para eso están los scripts de la skill
// `organizar` de universidad, con sus propias comprobaciones).
//
// Uso:
//   osascript -l JavaScript calendario.js AAAA-MM-DD AAAA-MM-DD
//
// Devuelve una lista JSON, ordenada por hora de inicio, con TODOS los calendarios salvo
// "Festivos en España" (que va aparte, con "festivo": true):
//   { "inicio": "AAAA-MM-DD HH:MM", "fin": "AAAA-MM-DD HH:MM", "todoElDia": false,
//     "calendario": "Clases", "titulo": "...", "lugar": "...", "notas": "...", "repite": false }
//
// Se diferencia de `clases.js listar/agenda` en que da también la hora de FIN (el panel la
// necesita para dibujar cada evento del tamaño de lo que dura) y lo devuelve en JSON.
// Usa EventKit, como clases.js: Application("Calendar") es lentísimo con calendarios de iCloud.

ObjC.import('EventKit');

const pad = n => String(n).padStart(2, '0');
const ns = d => $.NSDate.dateWithTimeIntervalSince1970(d.getTime() / 1000);
const js = d => new Date(d.timeIntervalSince1970 * 1000);
const fmt = d => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
const texto = v => (v && !v.isNil() ? v.js : '') || '';

function fecha(s, finDelDia) {
  const [y, m, d] = s.split('-').map(Number);
  return finDelDia ? new Date(y, m - 1, d, 23, 59, 59) : new Date(y, m - 1, d, 0, 0, 0);
}

function run(argv) {
  if (argv.length < 2) return JSON.stringify({ error: 'uso: calendario.js AAAA-MM-DD AAAA-MM-DD' });
  let store = $.EKEventStore.alloc.init;
  // Quien lee es el Python del panel y no la Terminal, y nunca había pedido el permiso: sin pedirlo, macOS
  // no enseña el aviso y no hay calendarios (27 sep). Se pide una vez y la respuesta queda guardada.
  const permiso = () => Number($.EKEventStore.authorizationStatusForEntityType($.EKEntityTypeEvent));
  if (permiso() === 0) {  // sin decidir
    let listo = false;
    store.requestFullAccessToEventsWithCompletion(function () { listo = true; });
    for (let i = 0; !listo && i < 500; i++) {  // hasta 25 s para pulsar "Permitir"
      $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.05));
    }
    store = $.EKEventStore.alloc.init;
  }
  const cals = store.calendarsForEntityType($.EKEntityTypeEvent);
  if (!Number(cals.count)) return JSON.stringify({ error: permiso() === 2
    ? 'permiso de Calendario denegado: Ajustes del Sistema → Privacidad y seguridad → Calendarios'
    : 'sin acceso al Calendario (permiso de macOS)' });

  const pred = store.predicateForEventsWithStartDateEndDateCalendars(
    ns(fecha(argv[0], false)), ns(fecha(argv[1], true)), cals);
  const evs = store.eventsMatchingPredicate(pred);

  const out = [];
  for (let i = 0; i < Number(evs.count); i++) {
    const e = evs.objectAtIndex(i);
    const cal = texto(e.calendar.title);
    out.push({
      inicio: fmt(js(e.startDate)),
      fin: fmt(js(e.endDate)),
      todoElDia: !!e.allDay,
      calendario: cal,
      festivo: /festivos|holidays/i.test(cal),
      titulo: texto(e.title),
      lugar: texto(e.location),
      notas: texto(e.notes).slice(0, 500),
      repite: !!e.hasRecurrenceRules,
    });
  }
  out.sort((a, b) => (a.inicio < b.inicio ? -1 : a.inicio > b.inicio ? 1 : 0));
  return JSON.stringify(out);
}
