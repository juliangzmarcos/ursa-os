// proyectos.swift — lo de fuera de la uni: en qué ha trabajado el último medio año, cada proyecto con lo suyo, y las ideas.
import SwiftUI

/// Cuándo ha guardado cambios, por día y por proyecto (panel/ventanas.py).
struct Actividad: Equatable {
    struct Uno: Equatable { let dias: [String: Int], total: Int, que: String }
    let desde: Date, hasta: Date, dias: [String: Int], repos: [String: Uno]
    init?(_ j: J) {
        guard let a = Fechas.lee(j["desde"].s), let b = Fechas.lee(j["hasta"].s) else { return nil }
        let cuenta = { (x: J) in ((x.v as? [String: Any]) ?? [:]).compactMapValues { ($0 as? NSNumber)?.intValue } }
        hasta = b; dias = cuenta(j["dias"])
        let primero = dias.keys.min().flatMap(Fechas.lee) ?? a
        desde = max(a, min(primero, Fechas.cal.date(byAdding: .weekOfYear, value: -11, to: b)!))  // desde que empezó, no meses en blanco
        repos = ((j["repos"].v as? [String: Any]) ?? [:]).mapValues {
            let x = J(v: $0); return Uno(dias: cuenta(x["dias"]), total: x["total"].n, que: x["que"].s)
        }
    }
    static func nivel(_ n: Int) -> Int { n == 0 ? 0 : n < 3 ? 1 : n < 8 ? 2 : n < 16 ? 3 : n < 30 ? 4 : 5 }
    /// Lo de cada una de las últimas `n` semanas, la de ahora al final.
    static func semanas(_ dias: [String: Int], _ hasta: Date, _ n: Int = 16) -> [Int] {
        var r = [Int](repeating: 0, count: n)
        for (d, k) in dias {
            if let f = Fechas.lee(d) { let s = Fechas.semanas(de: f, a: hasta); if (0..<n).contains(s) { r[n - 1 - s] += k } }
        }
        return r
    }
}

struct VistaProyectos: View {
    @Environment(Modelo.self) var m
    @State private var todas = false
    @State private var ancho: CGFloat = 0
    @State private var act: Actividad?
    @State private var encima: Date?
    /// Los que ha tocado hace menos, primero.
    private var repos: [Repo] { m.dia.repos.sorted { ($0.ultimo, $1.id) > ($1.ultimo, $0.id) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Titulo("Proyectos", "\(m.dia.repos.count) en tu Mac")
                    Spacer()
                    Button(con: "✨ Nuevo proyecto") { m.hacer(Accion(icono: "", texto: "", nombre: "nuevo-proyecto")) }.buttonStyle(
                        BotonMini(color: Tono.acento))
                }
                actividad
                if !m.dia.repos.isEmpty { TuParte() }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14, alignment: .top)], spacing: 14) {
                    ForEach(repos) { r in Carpeta(r: r, act: act?.repos[r.id], hasta: act?.hasta ?? m.ahora) }
                }
                if ancho >= 700 {
                    HStack(alignment: .top, spacing: 16) {
                        if !m.dia.ideas.isEmpty { ideas }; hecho
                    }
                } else {
                    if !m.dia.ideas.isEmpty { ideas }; hecho
                }
            }
            .padding(24).frame(maxWidth: 1180).frame(maxWidth: .infinity)
        }
        .mide($ancho)
        .task { if let j = try? await Panel.actividad() { let a = Actividad(j); withAnimation(.smooth) { act = a } } }
    }
    @ViewBuilder private var actividad: some View {
        if let a = act, !a.dias.isEmpty {
            Tarjeta(titulo: "Lo que has construido", nota: "desde \(Texto.mes(a.desde))") {
                HStack(alignment: .center, spacing: 26) {
                    ViewThatFits(in: .horizontal) {
                        ForEach([19, 16, 13, 10], id: \.self) { l in
                            MapaDeDias(
                                desde: a.desde, hasta: a.hasta, dias: a.dias, lado: CGFloat(l), color: Tono.proyecto, vacio: Tono.suave,
                                nivel: Actividad.nivel, que: "días con cambios guardados", encima: $encima)
                        }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        let n = encima.map { a.dias[Fechas.iso($0)] ?? 0 } ?? a.dias.values.reduce(0, +)
                        Text(Cuatri.miles(n)).font(.system(size: 30, weight: .bold).monospacedDigit()).contentTransition(.numericText())
                        Text(
                            encima.map { "\(n == 1 ? "cambio guardado" : "cambios guardados")\n\(Fechas.larga($0))" }
                                ?? "cambios guardados\nen \(a.dias.count) días"
                        ).font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(minWidth: 150, alignment: .leading)
                    Spacer(minLength: 0)
                }
            }
        }
    }
    private var ideas: some View {
        Tarjeta(titulo: "Ideas", nota: "★ prioridad") {
            if let i = m.dia.ideas.first(where: \.prioridad), m.dia.publicados == 0 {
                VStack(alignment: .leading, spacing: 6) {
                    Text(con: "🚀 La primera que podrías publicar").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(i.id).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
                    Button("Empezarla ›") { m.hacer(Accion(icono: "", texto: "", nombre: "nuevo-proyecto", p: ["texto": i.id])) }
                        .buttonStyle(BotonMini(color: Tono.acento))
                }
                .hueco(Tono.idea)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(m.dia.ideas.prefix(todas ? 99 : 8)) { i in
                    ConFicha {
                        Ficha(
                            etiqueta: i.prioridad ? "Idea · prioridad" : "Idea", color: Tono.idea, titulo: i.id, cuando: i.fase,
                            texto: i.como.isEmpty ? "" : "Cómo convertirlo en proyecto: " + i.como,
                            acciones: [Accion(icono: "✨", texto: "Empezar este proyecto", nombre: "nuevo-proyecto", p: ["texto": i.id])])
                    } etiqueta: {
                        HStack(alignment: .firstTextBaseline) {
                            Image(systemName: i.prioridad ? "star.fill" : "circle.fill").font(.system(size: i.prioridad ? 11 : 5))
                                .foregroundStyle(i.prioridad ? AnyShapeStyle(Tono.acento) : AnyShapeStyle(.tertiary)).frame(width: 14);
                            Text(i.id).lineLimit(2).multilineTextAlignment(.leading); Spacer(minLength: 0)
                        }.padding(.vertical, 6)
                    }
                }
                if m.dia.ideas.count > 8 {
                    Button(todas ? "Ver menos" : "Ver las \(m.dia.ideas.count - 8) más") { withAnimation(.snappy) { todas.toggle() } }
                        .buttonStyle(.plain).foregroundStyle(.secondary).font(.callout).padding(.top, 6)
                }
            }
        }
    }
    @ViewBuilder private var hecho: some View {
        let d = m.dia
        Tarjeta(titulo: "Hecho esta semana") {
            if d.logros.isEmpty && d.cambios == 0 { Text("Todavía nada. Lo que vayas terminando sale aquí.").foregroundStyle(.secondary) }
            ForEach(Array(d.logros.enumerated()), id: \.offset) { _, l in
                HStack(alignment: .firstTextBaseline) {
                    Text("✓").foregroundStyle(Tono.personal).fontWeight(.bold); Text(l).lineLimit(3)
                }
            }
            if d.cambios > 0 {
                HStack(alignment: .firstTextBaseline) {
                    Text("✓").foregroundStyle(Tono.personal).fontWeight(.bold); Text("\(d.cambios) cambios guardados en tus proyectos")
                }
            }
        }
    }
}

/// Un proyecto: qué es, cómo va y abrirlo.
private struct Carpeta: View {
    @Environment(Modelo.self) var m
    let r: Repo, act: Actividad.Uno?, hasta: Date
    @State private var encima = false
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(Texto.proyecto(r.nombre)).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                if r.github { Etiqueta(texto: "GitHub", color: Tono.personal) }
                Spacer(minLength: 0)
                if r.cambios > 0 { Etiqueta(texto: "\(r.cambios) sin guardar", color: Tono.plazo) }
            }
            Text(act?.que.isEmpty == false ? act!.que : "\((Persona.yo.raiz as NSString).lastPathComponent)/\(r.id)").font(.callout)
                .foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
            ritmo
            HStack(spacing: 6) {
                Text(ultimo).font(.caption).foregroundStyle(.secondary).lineLimit(1).help(r.mensaje)
                Spacer(minLength: 0)
                Button {
                    NSWorkspace.shared.open(URL(fileURLWithPath: Claude.dev + "/" + r.id))
                } label: {
                    Image(systemName: "folder")
                }.buttonStyle(BotonMini()).help("Abrir su carpeta").accessibilityLabel("Abrir la carpeta de \(r.nombre)")
                Button("Claude ›") { m.hacer(Accion(icono: "", texto: "", nombre: "proyecto", p: ["ruta": r.id])) }.buttonStyle(
                    BotonMini()
                ).help("Abrir Claude aquí").accessibilityLabel("Abrir Claude en \(r.nombre)")
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).carta().overlay {
            if encima { RoundedRectangle(cornerRadius: Estilo.radio(16)).strokeBorder(Tono.proyecto.opacity(0.4)) }
        }
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.12), value: encima)
    }
    private var ultimo: String {
        guard let f = Fechas.lee(r.ultimo) else { return "" }
        let n = Fechas.dias(de: f, a: m.ahora)
        return n <= 0 ? "Hoy" : n == 1 ? "Ayer" : n < 7 ? "Hace \(n) días" : Texto.mayuscula(Fechas.corta(f))
    }
    /// Las últimas dieciséis semanas, de un vistazo.
    private var ritmo: some View {
        let s = Actividad.semanas(act?.dias ?? [:], hasta), tope = Double(max(4, s.max() ?? 0))
        return HStack(alignment: .bottom, spacing: 2) {
            ForEach(s.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: Estilo.radio(1.5)).fill(
                    s[i] == 0 ? AnyShapeStyle(Tono.suave) : AnyShapeStyle(Tono.proyecto.opacity(i == s.count - 1 ? 1 : 0.6))
                ).frame(height: s[i] == 0 ? 2 : max(4, 24 * sqrt(Double(s[i]) / tope))).frame(maxWidth: .infinity)
            }
        }
        .frame(height: 24, alignment: .bottom).help(act.map { "\($0.total) cambios guardados en medio año" } ?? "").accessibilityHidden(
            true)
    }
}
