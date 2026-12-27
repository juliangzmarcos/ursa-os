// pintor.swift — el que pinta los widgets: va aparte de la app, como quiere Apple: lo abre el sistema cuando toca y le pide el día al panel de
// este Mac. Si no contesta, enseña lo último que trajo. Lo compilan app/construir.sh y app/iphone/construir.sh.
import SwiftUI
import WidgetKit

struct Entrada: TimelineEntry { let date: Date, dia: Dia, papel: [String: Int], hay: Bool, estilo = Estilo.yo }

struct Proveedor: TimelineProvider {
    private static let copia = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("widget.json")
    static func traer() async -> Entrada {
        var j = J(v: nil)
        #if os(iOS)
            if let g = Rutas.delWidget { j = J.fichero(g.path) }  // lo que ha dejado la app
        #endif
        if j["estado"]["generado"].hay {
        } else if let x = try? await Panel.todo(), x["estado"]["generado"].hay {
            j = x
            if let v = x.v,
                let d = try? JSONSerialization.data(withJSONObject: [
                    "estado": x["estado"].v ?? [:], "estudio": x["estudio"].v ?? [], "estilo": x["estilo"].v ?? [:],
                    "discreto": x["discreto"].b,
                ]), v is [String: Any]
            {
                try? d.write(to: copia, options: .atomic)
            }
        } else {
            j = J.fichero(copia.path)
        }
        Estilo.yo = Estilo(j["estilo"]); await Carrete.trae(.yo)
        let papel = j["estudio"].l.reduce(into: [String: Int]()) { $0[$1["dia"].s, default: 0] += $1["minutos"].n }
        let dia = Dia.de(j["estado"])
        return Entrada(date: Date(), dia: j["discreto"].b ? dia.paraEnsenar : dia, papel: papel, hay: j["estado"]["generado"].hay)
    }
    func placeholder(in c: Context) -> Entrada { Entrada(date: Date(), dia: Dia(), papel: [:], hay: false) }
    func getSnapshot(in c: Context, completion: @escaping (Entrada) -> Void) { Task { completion(await Self.traer()) } }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entrada>) -> Void) {
        Task {
            let e = await Self.traer()
            let todas = e.dia.momentos(e.date).map { Entrada(date: $0, dia: e.dia, papel: e.papel, hay: e.hay) }
            completion(Timeline(entries: todas, policy: .after(Date().addingTimeInterval(e.hay ? 1200 : 300))))
        }
    }
}

extension WidgetFamily {
    var talla: Talla {
        switch self {
        case .systemSmall: return .chico
        case .systemMedium: return .medio
        #if os(iOS)
            case .accessoryRectangular: return .tira
            case .accessoryCircular: return .redondo
            case .accessoryInline: return .linea
        #endif
        default: return .grande
        }
    }
}

/// El fondo y qué se abre al pulsarlo. Sin datos todavía, una frase.
struct Marco<C: View>: View {
    @Environment(\.widgetFamily) var familia
    let e: Entrada, ir: String
    @ViewBuilder var dentro: (Talla) -> C
    var body: some View {
        Group {
            if e.hay {
                dentro(familia.talla)
            } else {
                Text("Abre UrsaOS una vez y me pongo al día").font(.system(size: 12)).multilineTextAlignment(.center).foregroundStyle(
                    .secondary
                ).padding()
            }
        }
        .environment(\.locale, Fechas.es).fontDesign(e.estilo.tema.ficha.letra).widgetURL(URL(string: "ursaos://" + ir))
        .containerBackground(
            Tono.carta, for: .widget)
    }
}

private let casa: [WidgetFamily] = [.systemSmall, .systemMedium]
#if os(iOS)
    private let bloqueo: [WidgetFamily] = [.accessoryRectangular, .accessoryCircular, .accessoryInline]
#else
    private let bloqueo: [WidgetFamily] = []
#endif

struct TuDiaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "dia", provider: Proveedor()) { e in
            Marco(e: e, ir: "hoy") { WidgetDia(dia: e.dia, ahora: e.date, papel: e.papel[Fechas.iso(e.date)] ?? 0, talla: $0) }
        }
        .configurationDisplayName("Tu día").description("Qué tienes ahora y qué viene después.").supportedFamilies(
            casa + [.systemLarge] + bloqueo.filter { $0.talla != .redondo }
        ).contentMarginsDisabled()
    }
}
struct FinalesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "finales", provider: Proveedor()) { e in
            Marco(e: e, ir: "uni") { WidgetFinales(dia: e.dia, ahora: e.date, talla: $0) }
        }
        .configurationDisplayName("Cuenta atrás").description("Los días que faltan para tus exámenes y cuánto llevas preparado.")
        .supportedFamilies(casa + [.systemLarge] + bloqueo).contentMarginsDisabled()
    }
}
struct EstudioWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "estudio", provider: Proveedor()) { e in
            Marco(e: e, ir: "estudiar") { WidgetEstudio(dia: e.dia, ahora: e.date, papel: e.papel, talla: $0) }
        }
        .configurationDisplayName("Estudio").description("Lo que llevas hoy y tu semana. Al pulsarlo, a estudiar.").supportedFamilies(
            casa + bloqueo
        ).contentMarginsDisabled()
    }
}

@main struct Todos: WidgetBundle {
    var body: some Widget { TuDiaWidget(); FinalesWidget(); EstudioWidget() }
}
