// pruebas-del-modo-mesa.swift — qué se lee desde la silla en cada momento del día, y cuándo se queda encendida la pantalla.
import SwiftUI

extension Pruebas {
    static func deLejos() {
        #if os(macOS)
            func dice(_ d: DeLejos) -> [String] {
                [d.ahora.arriba, d.ahora.titulo, d.fin.map(Fechas.hora) ?? "", d.luego.map(\.hora).joined(separator: " ")]
            }
            igual(
                dice(DeLejos(dia(), t("12:00"))), ["Ahora", "Clase de guitarra con Leo en Soria", "13:45", "16:30"],
                "de lejos: lo de ahora, cuándo acaba y lo que viene")
            igual(dice(DeLejos(dia(), t("14:30"))).last, "", "de lejos: lo siguiente ya sale en grande y no se repite")
            let r = Reloj(fase: .estudio, inicio: t("14:10"), minutos: 50, que: "Álgebra", conClaude: 0)
            igual(
                dice(DeLejos(dia(), t("14:30"), reloj: r)), ["Quedan 30 min", "Álgebra", "15:00", "16:30"],
                "de lejos: con el reloj en marcha, lo que queda")
            igual(DeLejos(dia(), t("14:59"), reloj: r).ahora.arriba, "Queda 1 min", "de lejos: un minuto, en singular")
            igual(
                dice(
                    DeLejos(dia(), t("15:02"), reloj: Reloj(fase: .descanso, inicio: t("15:00"), minutos: 10, que: "Álgebra", conClaude: 0))
                ),
                ["Descanso", "Quedan 8 min", "15:10", "16:30"], "de lejos: el descanso")
            igual(DeLejos(dia(), t("15:12"), recordar: "Álgebra").ahora.titulo, "Álgebra", "de lejos: al volver, lo que estaba haciendo")
            igual(
                DeLejos(dia(), t("12:00")).dicho.hasPrefix("12:00. Ahora: Clase de guitarra"), true,
                "de lejos: lo que lee un lector de pantalla")
            igual(
                [
                    CGSize(width: 1440, height: 900), CGSize(width: 2880, height: 1800), CGSize(width: 2880, height: 900),
                    CGSize(width: 300, height: 200),
                ].map(
                    DeLejos.escala), [1, 2, 1, 0.4], "de lejos: a la medida de la pantalla")
            let velas: [(ve: Bool, cable: Bool, quieto: Double)] = [
                (true, true, 60), (false, true, 60), (true, false, 60), (true, true, 4 * 3600),
            ]
            igual(
                velas.map { EnVela.toca(seVe: $0.ve, cargador: $0.cable, quieto: $0.quieto) },
                [true, false, false, false], "de lejos: la pantalla, encendida solo si se mira, con cargador y sin que lleve horas olvidada"
            )
            // Lo que queda de Claude, como llega del panel
            let j = { (x: [String: Any]) in Cupo(J(v: x)) },
                c = j([
                    "hay": true, "titulo": "Te queda el 12 % de Claude", "detalle": "Se renueva a las 19:20.", "queda": 0.12, "poco": true,
                    "cuando": "2027-05-12 16:00",
                ])
            igual([c?.corto, c?.pila], ["12 %", "battery.25percent"], "cupo: en corto")
            igual(
                ["16:20", "16:40"].map { c?.dicho(Fechas.lee("2027-05-12 " + $0)!) },
                [
                    "Te queda el 12 % de Claude. Se renueva a las 19:20.",
                    "Te queda el 12 % de Claude. Se renueva a las 19:20. Mirado a las 16:00.",
                ], "cupo: si es de hace rato, lo dice")
            igual([j([:]), j(["hay": false]), j(["hay": true])], [nil, nil, nil], "cupo: sin dato, nada")
            // El reloj de lo que se mueve a ratos: 10 veces por segundo mientras pasa, y nada (o poco) el resto
            func vueltas(_ r: ARatos, _ dura: Double) -> [Int] {
                let de = Date(timeIntervalSinceReferenceDate: 14 * 1000 + 1); var pasa = 0, no = 0
                for x in r.entries(from: de, mode: .normal).lazy.prefix(4000) {
                    guard x.timeIntervalSince(de) < dura else { break }
                    if x.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 14) < 3 { pasa += 1 } else { no += 1 }
                }
                return [pasa, no]
            }
            let enPunto = { (p: Bool) in
                Array(EnPunto(parado: p).entries(from: Date(timeIntervalSinceReferenceDate: 130), mode: .normal).prefix(3))
            }
            igual(enPunto(false).map(\.timeIntervalSinceReferenceDate), [130, 180, 240], "de lejos: cambia en punto de cada minuto")
            igual(enPunto(true).count, 1, "de lejos: y si no se ve, ni se despierta")
            igual(
                vueltas(ARatos(cada: 14, dura: 3, cuadros: 10), 140).map { ($0 + 5) / 10 }, [30, 1],
                "a ratos: entre una vez y otra, ni se despierta")
            igual(
                vueltas(ARatos(cada: 14, dura: 3, cuadros: 10, reposo: 2), 140).map { ($0 + 5) / 10 }, [30, 22],
                "a ratos: o va más tranquilo")
        #endif
    }
}
