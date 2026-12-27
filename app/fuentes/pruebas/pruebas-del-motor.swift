// pruebas-del-motor.swift — que la app encienda y apague lo de dentro (pruebas/motor-de-la-app.sh).
import SwiftUI

#if os(macOS)
    @MainActor enum PruebasDelMotor {
        private static var bien = 0, mal = 0
        private static func igual<T: Equatable>(_ a: T, _ b: T, _ que: String) {
            if a == b { bien += 1 } else { mal += 1; print("✗ \(que): \(a), y tenía que ser \(b)") }
        }
        private static func espera(_ tope: Double = 12, _ f: () -> Bool) -> Bool {
            let fin = Date().addingTimeInterval(tope)
            while Date() < fin { if f() { return true }; RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
            return f()
        }
        private static func haz(_ f: @escaping () async -> Void) {
            var ya = false
            Task {
                await f(); ya = true
            }
            _ = espera(30) { ya }
        }
        private static func ultimo(_ q: String) -> Int32? {
            (try? String(contentsOfFile: Rutas.ursa + "/\(q).vivo", encoding: .utf8))?.split(separator: "\n").last.flatMap { Int32($0) }
        }
        /// Lo que deja escrito el instalador, o «instalar.py --quitar».
        private static func puesto(_ si: Bool) {
            try? #"{"dentro": \#(si), "encendidas": ["panel", "bot"]}"#.write(
                toFile: Rutas.ursa + "/estado/motor.json", atomically: true, encoding: .utf8)
        }
        private static func vive(_ q: String) -> Bool { ultimo(q).map { kill($0, 0) == 0 } ?? false }

        static func todas() -> Int32 {
            guard Motor.puede, ProcessInfo.processInfo.environment["URSA_MOTOR_PRUEBA"] != nil else { print("solo en una copia"); return 2 }
            let m = Motor()
            m.encender(); haz { await m.mirar() }
            igual([m.pid == nil, m.hay.dentro], [true, false], "sin pasar el instalador, la app no enciende nada")
            puesto(true); m.encender()
            igual(
                espera {
                    haz { await m.mirar() }; return m.hay.vivo
                }, true, "con el instalador pasado, sí")
            igual([m.hay.dentro, m.dice == nil], [true, true], "y sin quejas")
            igual(espera { vive("panel") && vive("bot") }, true, "el panel y el bot, en marcha")
            haz { await m.poner("bot", false) }
            igual(espera { !vive("bot") }, true, "apagar Telegram lo para"); igual(vive("panel"), true, "y lo demás sigue")
            haz { await m.poner("bot", true) }; igual(espera { vive("bot") }, true, "y se vuelve a encender")
            haz { await m.poner("panel", false) }; igual(m.dice != nil, true, "sin el panel, no")
            let antes = m.pid ?? 0, elBot = ultimo("bot"); kill(antes, SIGKILL)
            igual(espera(20) { (m.pid ?? antes) != antes && vive("panel") && vive("bot") }, true, "si se cae, la app lo levanta")
            igual(espera { ultimo("bot") != elBot && vive("bot") }, true, "y no quedan dos");
            igual(elBot.map { kill($0, 0) == 0 }, false, "el de antes, fuera")
            let t = Date(); m.apagar()
            igual([vive("panel"), vive("bot"), m.pid != nil], [false, false, false], "al salir no queda nada")
            igual(Date().timeIntervalSince(t) < 5, true, "y no tarda"); m.encender(); igual(m.pid == nil, true, "saliendo, no vuelve")
            let n = Motor(); n.encender(); igual(espera { vive("panel") }, true, "al abrirla otra vez, sola")
            puesto(false)
            igual(espera { !vive("panel") && n.pid == nil }, true, "al quitar UrsaOS, la app lo suelta"); n.apagar()
            print("motor: \(bien) bien, \(mal) mal"); return mal == 0 ? 0 : 1
        }
    }
#endif
