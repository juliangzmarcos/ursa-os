// avisador.swift — los avisos de la app, con su icono: cuándo toca estudiar, el buenos días y lo que dejen las tareas.
// Qué se dice y con qué palabras, corto y sin nada técnico.
import AppKit
import Observation
import ServiceManagement
import UserNotifications

/// Un aviso de estudio que toca ahora.
struct Toque: Equatable {
    let clave: String, titulo: String, texto: String, evento: Evento
}

enum Toques {
    static let empujonesAlDia = 2

    /// Función pura, para poder probarla. `dados`: claves ya avisadas; `saltados`: bloques a los que ha dicho «Hoy no».
    /// Al empezar cada bloque, uno. Si a los 20 min no ha empezado, otro. Y si a las 19:30 no ha hecho nada, el último.
    static func que(_ dia: Dia, _ t: Date, dados: Set<String>, saltados: Set<String>, luego: [String: Date] = [:], papel: Date? = nil)
        -> Toque?
    {
        let hoy = Fechas.iso(t), bloques = dia.estudio(t).filter { !saltados.contains($0.id) }
        let empujones = dados.filter { $0.hasPrefix(hoy + " empujón") }.count
        for e in bloques {
            let desde = luego[e.id] ?? e.inicio, min = t.timeIntervalSince(desde) / 60
            // Con Claude o en papel. Lo de la mañana no cuenta para el bloque de la tarde
            let empezado = [dia.ultimoUni, papel].compactMap { $0 }.contains { $0 >= e.inicio.addingTimeInterval(-600) }
            if empezado { continue }
            let toca = "\(hoy) toca \(e.id)\(luego[e.id] == nil ? "" : " luego")"
            if (0..<12).contains(min), !dados.contains(toca) {
                return Toque(
                    clave: toca, titulo: "📚 Time for \(e.titulo)",
                    texto: [Texto.mayuscula(e.detalle), "\(Fechas.duracion(e.minutos)). Phone away and off you go."].filter { !$0.isEmpty }
                        .joined(separator: " · "), evento: e)
            }
            let empujon = "\(hoy) empujón \(e.id)"
            if (20..<60).contains(min), !dados.contains(empujon), empujones < empujonesAlDia, Fechas.cal.component(.hour, from: t) < 22 {
                return Toque(
                    clave: empujon, titulo: "🌱 Shall we start with 10 minutes?",
                    texto: "You had \(e.titulo) at \(Fechas.hora(e.inicio)). Ten minutes and then you decide, or we move it to another time.", evento: e
                )
            }
        }
        // Lo que cuenta es el total del día, no la hora: por la tarde, uno más si no ha hecho nada
        let c = Fechas.cal.dateComponents([.hour, .minute], from: t), minuto = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let tarde = hoy + " empujón tarde"
        if let e = bloques.first, dia.estudiado == 0, papel == nil, bloques.allSatisfy({ $0.fin < t }),
            (19 * 60 + 30..<21 * 60).contains(minuto), !dados.contains(tarde), empujones < empujonesAlDia
        {
            return Toque(
                clave: tarde, titulo: "🌙 There’s still time for a bit",
                texto: "You had \(Fechas.duracion(bloques.reduce(0) { $0 + $1.minutos })) of study today. Even a short stretch counts.",
                evento: e)
        }
        return nil
    }
}

@Observable final class Avisador: NSObject, UNUserNotificationCenterDelegate {
    enum Permiso { case sinSaber, sinPedir, si, no }
    var permiso: Permiso = .sinSaber
    var estudio: Bool { didSet { d.set(estudio, forKey: "estudio") } }
    var manana: Bool { didSet { d.set(manana, forKey: "manana") } }
    var deUrsa: Bool { didSet { d.set(deUrsa, forKey: "deUrsa") } }
    var alIniciar = false
    var falloInicio: String?
    var inicioContestado = UserDefaults.standard.bool(forKey: "inicioContestado")
    var preguntaInicio: Bool { permiso == .si && !alIniciar && !inicioContestado }

    @ObservationIgnored private let d = UserDefaults.standard
    @ObservationIgnored private var centro: UNUserNotificationCenter?
    @ObservationIgnored private weak var modelo: Modelo?
    @ObservationIgnored var abrirVentana: (() -> Void)?

    override init() {
        let d = UserDefaults.standard
        d.register(defaults: ["estudio": true, "manana": true, "deUrsa": true])
        estudio = d.bool(forKey: "estudio"); manana = d.bool(forKey: "manana"); deUrsa = d.bool(forKey: "deUrsa")
        super.init()
    }

    func arrancar(_ m: Modelo) {
        modelo = m
        if Demo.si { return }  // ni pide permiso ni avisa
        let c = UNUserNotificationCenter.current()
        centro = c
        c.delegate = self
        let b = { (id: String, t: String) in
            UNNotificationAction(identifier: id, title: t, options: ["voy", "cierre", "diez", "hueco"].contains(id) ? [.foreground] : [])
        }
        c.setNotificationCategories([
            UNNotificationCategory(
                identifier: "estudio", actions: [b("voy", "Let’s go 💪"), b("luego", "In 15 min"), b("no", "Not today")], intentIdentifiers: []),
            UNNotificationCategory(
                identifier: "empujon",
                actions: [b("diez", "Just 10 minutes"), b("voy", "With Claude"), b("hueco", "Move it to another time"), b("no", "Not today")],
                intentIdentifiers: []),
            UNNotificationCategory(identifier: "sigue", actions: [b("sigo", "Keep going"), b("vale", "I’m stopping here")], intentIdentifiers: []),
            UNNotificationCategory(identifier: "cierre", actions: [b("cierre", "Do it now")], intentIdentifiers: []),
        ])
        mirarPermiso()
        alIniciar = SMAppService.mainApp.status == .enabled
        m.alCambiar = { [weak self] in self?.mirar($0) }
        // Sin permiso de avisos, al menos suena
        m.alAcabar = { [weak self] a, b in
            if self?.permiso == .si {
                self?.mandar("reloj", a, b, categoria: m.seguir != nil ? "sigue" : "", datos: ["ver": "hoy"])
            } else {
                NSSound(named: "Glass")?.play()
            }
        }
        // La primera vez, lo que ya había en la lista no se enseña
        if d.object(forKey: "ultimoAviso") == nil { d.set(J.fichero(Rutas.avisos).l.map { $0["id"].n }.max() ?? 0, forKey: "ultimoAviso") }
    }

    func mirarPermiso() {
        centro?.getNotificationSettings { s in
            DispatchQueue.main.async {
                self.permiso =
                    switch s.authorizationStatus {
                    case .notDetermined: .sinPedir;
                    case .denied: .no;
                    default: .si
                    }
            }
        }
    }
    func pedir() { centro?.requestAuthorization(options: [.alert, .sound]) { _, _ in self.mirarPermiso() } }

    func noAlIniciar() { inicioContestado = true; d.set(true, forKey: "inicioContestado") }
    func ponerAlIniciar(_ si: Bool) {
        noAlIniciar()  // ya ha contestado: no se le vuelve a preguntar
        do { if si { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; falloInicio = nil } catch {
            falloInicio = "Your Mac wouldn’t let me change it: \(error.localizedDescription)"
        }
        alIniciar = SMAppService.mainApp.status == .enabled
        if SMAppService.mainApp.status == .requiresApproval {
            falloInicio = "Your permission is missing: System Settings → General → Login Items → UrsaOS."
        }
    }

    // ---- cada vez que se relee el día
    private func conjunto(_ k: String) -> Set<String> { Set(d.stringArray(forKey: k) ?? []) }
    /// Solo se guarda lo de hoy: el resto ya no sirve.
    private func suma(_ k: String, _ v: String, _ t: Date) {
        d.set(Array(conjunto(k).filter { $0.hasPrefix(Fechas.iso(t)) }.union([v])), forKey: k)
    }

    func mirar(_ m: Modelo) {
        guard permiso == .si, m.hayDatos else { return }
        let t = m.ahora
        let ultimo = d.integer(forKey: "ultimoAviso"), nuevos = m.avisos.filter { $0.id > ultimo }
        if let max = nuevos.map(\.id).max() { d.set(max, forKey: "ultimoAviso") }
        if deUrsa {
            for a in nuevos where t.timeIntervalSince(a.cuando) < 1800 {
                mandar("ursa-\(a.id)", a.titulo, a.texto, categoria: a.tipo == "cierre" ? "cierre" : "", datos: ["ver": "avisos"])
            }
        }

        if (9..<22).contains(Fechas.cal.component(.hour, from: t)), let p = AppDelIPhone.puesta(), p.urge(t),
            d.object(forKey: "iphoneCaduca") as? Date != p.caduca
        {
            d.set(p.caduca, forKey: "iphoneCaduca")
            mandar(
                "iphone", "📱 Your iPhone app is about to expire", "Connect it to your Mac and, in Settings → iPhone, press “Renew it”. It takes a minute.",
                datos: ["ver": "hoy"])
        }
        // Con los datos viejos no se sabe si ha empezado: mejor callarse
        guard m.viejo == nil else { return }
        let hora = Fechas.cal.component(.hour, from: t), hoy = Fechas.iso(t)
        if manana, (6..<13).contains(hora), d.string(forKey: "buenosDias") != hoy {
            d.set(hoy, forKey: "buenosDias")
            let (a, b) = m.dia.titular(t)
            mandar(
                "dia-\(hoy)", "☀️ " + Saludo.de(Fechas.cal.date(bySettingHour: 9, minute: 0, second: 0, of: m.ahora)!),
                [a, b].filter { !$0.isEmpty }.joined(separator: ". "), datos: ["ver": "hoy"],
                foto: Foto.delDia(m.dia, t, m.deViaje ? nil : m.tiempo))
        }
        let luego = (d.dictionary(forKey: "luego") as? [String: Date] ?? [:]).filter { Fechas.cal.isDate($0.value, inSameDayAs: t) }
        // Con el reloj en marcha ya está estudiando, aunque Claude no lo vea
        if estudio, m.reloj == nil, m.enExamen == nil,
            let q = Toques.que(m.dia, t, dados: conjunto("dados"), saltados: conjunto("saltados"), luego: luego, papel: m.ultimoPapel)
        {
            suma("dados", q.clave, t)
            mandar(
                q.clave, q.titulo, q.texto, categoria: q.clave.contains("empujón") ? "empujon" : "estudio", datos: ["evento": q.evento.id])
        }
    }

    private func mandar(
        _ id: String, _ titulo: String, _ texto: String, categoria: String = "", datos: [String: String] = [:], foto: Data? = nil
    ) {
        let c = UNMutableNotificationContent()
        c.title = titulo; c.body = texto; c.sound = .default; c.categoryIdentifier = categoria; c.userInfo = datos
        if let foto {
            let u = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
            if (try? foto.write(to: u)) != nil, let a = try? UNNotificationAttachment(identifier: "dia", url: u) { c.attachments = [a] }
        }
        centro?.add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
    }

    // ---- lo que toca en el aviso
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let datos = r.notification.request.content.userInfo, id = datos["evento"] as? String, ver = datos["ver"] as? String,
            accion = r.actionIdentifier
        await MainActor.run {
            guard let m = modelo else { return }
            let e = m.dia.eventos.first { $0.id == id }
            switch accion {
            case "voy": Claude.estudiar(e)
            case "diez": abrirVentana?(); NSApp.activate(); m.soloDiez(e)
            case "sigo": if let r = m.seguir { m.sigo(r) }
            case "vale": m.seguir = nil
            case "cierre": m.hacer(.cierre)
            case "no": if let id { suma("saltados", id, m.ahora) }
            case "luego":
                if let id {
                    var l = d.dictionary(forKey: "luego") ?? [:]
                    l[id] = m.ahora.addingTimeInterval(900)
                    d.set(l, forKey: "luego")
                }
            case UNNotificationDismissActionIdentifier: break
            default:
                m.seccion = ver == "avisos" ? .avisos : .hoy
                abrirVentana?()
                NSApp.activate()
                if m.seguir != nil { m.abrirRincon() }
            }
        }
    }
}
