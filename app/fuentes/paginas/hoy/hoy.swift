// hoy.swift — la portada: qué partes tiene, cuándo sale cada una y en qué orden. Cada mundo la compone a su manera (mundos/).
import SwiftUI

/// La portada. Cada mundo la compone a su manera (mundos/); aquí están sus partes y lo que se dice arriba.
struct VistaHoy: View {
    var body: some View { Mundos.yo.hoy() }
}

/// Lo de arriba del todo: qué hay ahora, en una frase, y qué se puede hacer.
struct LoDeArriba {
    let saludo: String, fecha: String, grande: String, detalle: String, todoElDia: [String], tiempo: Tiempo?, accion: Accion
    init(_ m: Modelo) {
        let t = m.dia.titular(m.ahora, papel: m.papelHoy)
        saludo = Saludo.de(m.ahora); fecha = Texto.mayuscula(Fechas.larga(m.ahora)); grande = t.0; detalle = t.1
        todoElDia = m.dia.delDia(m.ahora).filter(\.todoElDia).map { Texto.partir($0.crudo).0 }
        tiempo = m.deViaje ? nil : m.tiempo; accion = m.dia.accionDeAhora(m.ahora, papel: m.papelHoy)
    }
    /// Lo que queda de día, contado en dos o tres frases: lo que viene con hora, lo de la lista y el examen más cercano.
    static func cronica(_ m: Modelo) -> String {
        let luego = m.dia.conHora(m.ahora).filter { $0.inicio > m.ahora }.map { "\($0.titulo) a las \(Fechas.hora($0.inicio))" }
        let lista = m.dia.cosas.filter { !m.oculta($0.idHecho) && !$0.pasada(m.ahora) }.count
        var f = [luego.isEmpty ? "No queda nada más con hora." : "Después, \(Texto.y(luego))."]
        if lista > 0 { f.append(lista == 1 ? "En la lista queda una cosa." : "En la lista quedan \(lista) cosas.") }
        if let x = m.dia.plazos.first(where: { $0.tipo == "examen" }) { f.append("\(x.titulo), \(x.falta(m.ahora).lowercased()).") }
        return f.joined(separator: " ")
    }
    /// «3°–12° en Madrid»
    var grados: String { tiempo.map { "\($0.min)°–\($0.max)°" + (Persona.yo.ciudad.isEmpty ? "" : " en " + Persona.yo.ciudad) } ?? "" }
}

/// Las partes que se le digan, sin las que haya quitado en Ajustes ni las que ahora no tienen nada.
struct PartesDeHoy: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    let cuales: [ParteDeHoy]
    var estrecha = false
    init(_ c: [ParteDeHoy], estrecha: Bool = false) { cuales = c; self.estrecha = estrecha }
    var body: some View { ForEach(cuales.filter { $0.sale(m, sin: sin, movil: movil) }) { $0.vista(estrecha) } }
}

/// La portada sin más: una cabecera con el dibujo del mundo y dos columnas. Es la de los mundos que no traen la suya, y la del iPhone.
struct HoyDeSerie: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    @State private var ancho: CGFloat = 0
    static let izquierda = [ParteDeHoy.espera, .atras, .promesa, .orden, .dia, .colocar],
        derecha = [ParteDeHoy.estudio, .cuenta, .claude, .noticias, .atajos, .entrada],
        seguidas = [ParteDeHoy.espera, .atras, .estudio, .promesa, .orden, .dia, .cuenta, .claude, .noticias, .atajos, .entrada, .colocar]
    var hueco: CGFloat = 16
    var body: some View {
        ScrollView {
            VStack(spacing: hueco) {
                Cabecera(dia: m.dia, ahora: m.ahora, tiempo: m.deViaje ? nil : m.tiempo, accion: LoDeArriba(m).accion)
                Barra()
                AvisosDeHoy()
                ColumnasDeHoy(ancho: ancho, hueco: hueco)
                #if os(iOS)
                    Enlace()
                #endif
            }
            .padding(movil ? 16 : 24).frame(maxWidth: 1180).frame(maxWidth: .infinity)
        }
        .mide($ancho)
    }
}

/// Las partes en dos columnas, o en una si no hay sitio.
struct ColumnasDeHoy: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    let ancho: CGFloat
    var hueco: CGFloat = 16
    var body: some View {
        let sale = { (p: ParteDeHoy) in p.sale(m, sin: sin, movil: movil) }, lado = min(330, ancho * 0.35)
        let izq = HoyDeSerie.izquierda.filter(sale), der = HoyDeSerie.derecha.filter(sale)
        if ancho < 740 {
            PartesDeHoy(HoyDeSerie.seguidas, estrecha: ancho < 620)
        } else if izq.isEmpty || der.isEmpty {
            PartesDeHoy(izq + der)
        } else {
            HStack(alignment: .top, spacing: hueco) {
                VStack(spacing: hueco) { PartesDeHoy(izq, estrecha: ancho - lado < 684) }.frame(maxWidth: .infinity)
                VStack(spacing: hueco) { PartesDeHoy(der, estrecha: true) }.frame(width: lado)
            }
        }
    }
}

/// Las tarjetas de «Hoy». Las que él quite en Ajustes no salen (guarda las quitadas: si llega una nueva, sale).
enum ParteDeHoy: String, CaseIterable, Identifiable {
    case espera = "Te espera"
    case atras = "Lo que se quedó atrás"
    case promesa = "Tu promesa"
    case orden = "Hoy, por orden"
    case dia = "Tu día"
    case colocar = "Sin colocar"
    case estudio = "Estudio"
    case cuenta = "Cuenta atrás"
    case noticias = "El oso de las noticias"
    case claude = "Abrir Claude en…"
    case atajos = "Atajos"
    case entrada = "Entrada"
    var id: String { rawValue }
    var deEstudiar: Bool { self == .estudio || self == .entrada || self == .cuenta || self == .atras }
    static func quitadas(_ s: String) -> Set<ParteDeHoy> { Set(s.split(separator: "|").compactMap { ParteDeHoy(rawValue: String($0)) }) }
    static func poner(_ s: String, _ p: ParteDeHoy, _ si: Bool) -> String {
        var q = quitadas(s); if si { q.remove(p) } else { q.insert(p) }
        return allCases.filter(q.contains).map(\.rawValue).joined(separator: "|")
    }
    @ViewBuilder func vista(_ estrecha: Bool = false) -> some View {
        switch self {
        case .espera: TeEspera()
        case .atras: SeQuedoAtras()
        case .promesa: Promesa(estrecha: estrecha)
        case .orden: PorOrden()
        case .dia: TuDia()
        case .colocar: SinColocar()
        case .estudio: Estudio()
        case .cuenta: CuentaAtras()
        case .noticias: OsoDeLasNoticias()
        case .claude: AbrirClaude()
        case .atajos: Atajos()
        case .entrada: Entrada()
        }
    }
    /// ¿Sale ahora? Si no la ha quitado, le sirve y tiene algo que decir.
    func sale(_ m: Modelo, sin: String, movil: Bool = false) -> Bool {
        if Self.quitadas(sin).contains(self) || deEstudiar && Persona.yo.hay && Persona.yo.estudios.isEmpty { return false }
        switch self {
        case .espera: return !m.dia.sesiones.isEmpty || !m.dia.cerrables.isEmpty
        case .atras: return !m.porDecidir.isEmpty || !m.dia.camino.atrasados(m.ahora).isEmpty && !SeQuedoAtras.hoyNo(m.ahora)
        case .promesa: return !m.dia.promesa.isEmpty || m.dia.promesas > 0
        case .dia: return !m.dia.conHora(m.ahora).isEmpty || !m.dia.conHora(m.ahora.addingTimeInterval(86400)).isEmpty
        case .colocar: return !m.dia.sinColocar.isEmpty
        case .cuenta: return !CuentaAtras.cuales(m).isEmpty
        case .noticias: return !m.dia.noticias.isEmpty
        case .entrada: return !movil
        case .orden, .estudio, .claude, .atajos: return true
        }
    }
}

extension Dia {
    /// Qué botón va en la cabecera, según el momento (la tarjeta «momento» del panel).
    func accionDeAhora(_ t: Date, papel: Int = 0) -> Accion {
        if let e = conHora(t).first(where: { $0.tipo == "clase" && $0.inicio <= t && t < $0.fin }) {
            return Accion(icono: "🏫", texto: "Tomar notas con Claude", nombre: "en-clase", p: ["asig": e.asignatura])
        }
        if let e = estudio(t).first(where: { $0.inicio <= t && t < $0.fin }) {
            return Accion(icono: "📖", texto: "Vamos a estudiar", nombre: "estudiar", p: ["asig": e.asignatura])
        }
        // El momento lo dice el panel, y puede ser de hace horas: recién abierta a las seis de la mañana, ya no es hora de cerrar el día
        let h = Fechas.cal.component(.hour, from: t)
        if modo == "noche", h >= 21 || h < 5 { return cerrado ? .cerrado : .cierre }
        if let e = pendiente(t, papel: papel)?.evento {
            return Accion(icono: "📖", texto: "Vamos a estudiar", nombre: "estudiar", p: ["asig": e.asignatura])
        }
        if modo == "tarde", let a = asignaturas.max(by: { $0.sinApuntes < $1.sinApuntes }), a.sinApuntes > 0 {
            return Accion(icono: "📝", texto: "Apuntes de \(a.nombre)", nombre: "apuntes", p: ["asig": a.id])
        }
        return .queHago
    }
}
