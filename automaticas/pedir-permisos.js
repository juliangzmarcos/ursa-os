// pedir-permisos.js — lo lanza lib.sh al empezar cada tarea automática.
//
// Quien pide los permisos no es la Terminal, sino el programa de la tarea: si
// nunca los ha pedido, macOS no enseña el aviso y Calendario y Recordatorios salen vacíos (pasó con el
// panel el 27 sep). Aquí se piden, solo si están sin decidir; la respuesta queda guardada y las
// siguientes veces no se pregunta. macOS espera a que se conteste: el tope (90 s) lo pone lib.sh.
ObjC.import('EventKit');

const ESTADOS = ['sin decidir', 'restringido', 'denegado', 'permitido', 'solo escritura'];

function run() {
  const store = $.EKEventStore.alloc.init;
  const estado = tipo => Number($.EKEventStore.authorizationStatusForEntityType(tipo));
  const esperar = listo => {
    for (let i = 0; !listo() && i < 1200; i++) {
      $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.05));
    }
  };
  if (estado($.EKEntityTypeEvent) === 0) {
    let listo = false;
    store.requestFullAccessToEventsWithCompletion(function () { listo = true; });
    esperar(() => listo);
  }
  if (estado($.EKEntityTypeReminder) === 0) {
    let listo = false;
    store.requestFullAccessToRemindersWithCompletion(function () { listo = true; });
    esperar(() => listo);
  }
  return 'Calendario: ' + ESTADOS[estado($.EKEntityTypeEvent)] + ' · Recordatorios: ' + ESTADOS[estado($.EKEntityTypeReminder)];
}
