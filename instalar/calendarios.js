// calendarios.js — cómo se llaman los calendarios en los que se puede escribir y los demás, para elegirlos al instalar. Solo los nombres.
ObjC.import('EventKit');
function run() {
  const store = $.EKEventStore.alloc.init;
  let listo = null;
  const fin = (ok) => { listo = !!ok; };
  if (store.respondsToSelector('requestFullAccessToEventsWithCompletion:')) store.requestFullAccessToEventsWithCompletion(fin);
  else store.requestAccessToEntityTypeCompletion($.EKEntityTypeEvent, fin);
  for (let i = 0; listo === null && i < 1000; i++) $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.05));
  if (!listo) return 'no';
  const cs = store.calendarsForEntityType($.EKEntityTypeEvent), out = [];
  for (let i = 0; i < Number(cs.count); i++) out.push(ObjC.unwrap(cs.objectAtIndex(i).title));
  return JSON.stringify([...new Set(out)]);
}
