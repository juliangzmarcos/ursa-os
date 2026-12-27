// uni.swift — la uni: los finales con lo que toca, y cómo va cada asignatura (el estudio y las notas, juntos).
import SwiftUI

struct VistaUni: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    var body: some View {
        #if os(macOS)
            if let d = m.duda {
                VistaDuda(d, desde: m.dia.asignaturas.first { $0.id == m.asignatura }).transition(
                    .move(edge: .trailing).combined(with: .opacity))
            } else {
                dentro
            }
        #else
            dentro
        #endif
    }
    @ViewBuilder private var dentro: some View {
        if let a = m.dia.asignaturas.first(where: { $0.id == m.asignatura }) {
            if m.enHojas {
                VistaHojas(a: a).id(a.id).transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                VistaAsignatura(a: a).transition(.move(edge: .trailing).combined(with: .opacity))
            }
        } else {
            todo
        }
    }
    /// A quien acaba de instalarlo: qué falta aquí y el botón para ponerlo, el mismo de «Empieza por aquí».
    private var sinCurso: some View {
        let yo = Persona.yo, paso = yo.empezar.first { $0.carpeta == yo.estudios }
        return ContentUnavailableView {
            Label("Aún no hay asignaturas", systemImage: "graduationcap")
        } description: {
            Text(paso?.detalle ?? "Dile a Claude cuáles tienes: con una foto del horario le basta.")
        } actions: {
            #if os(macOS)
                Button(paso?.titulo ?? "Monta tu curso") {
                    Claude.abrir(yo.estudios, paso?.dile ?? "Vamos a montar mi curso. Dime qué te hace falta.")
                }
                .buttonStyle(BotonMini(color: Tono.acento))
            #endif
        }
        .frame(maxWidth: .infinity, minHeight: 300)
    }
    private var todo: some View {
        ScrollViewReader { r in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Titulo("Uni")
                    if movil { ElCamino() }  // en el móvil, los finales llenan la pantalla
                    let f = m.dia.finales.sorted { $0.fecha < $1.fecha }
                    if !f.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            // las que hay llenan la fila
                            HStack(alignment: .top, spacing: 16) { ForEach(f.prefix(4)) { TarjetaFinal(f: $0).frame(minWidth: 235) } }
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 250), spacing: 16, alignment: .top)], alignment: .leading, spacing: 16
                            ) { ForEach(f) { TarjetaFinal(f: $0) } }
                        }
                    }
                    #if os(macOS)
                        BuscarEnApuntes()
                    #endif
                    if !movil { ElCamino() }
                    ApuntesDeClase()
                    GrupoDeClase().id("grupo")
                    SemanaDeEstudio()
                    if !m.dia.asignaturas.isEmpty { Asignaturas() }
                    TuCuatri()
                    if f.isEmpty && m.dia.asignaturas.isEmpty { sinCurso }
                }
                .padding(movil ? 16 : 24).frame(maxWidth: 1180).frame(maxWidth: .infinity)
            }
            .task { repeat { await m.mirarClases(); try? await Task.sleep(for: .seconds(90)) } while !Task.isCancelled }
            .task(id: m.grupo.buscada) {  // primero se llega y luego se abre: el globo se queda donde está el botón
                guard m.grupo.buscada, (try? await Task.sleep(for: .milliseconds(250))) != nil else { return }
                r.scrollTo("grupo", anchor: .center)
                guard (try? await Task.sleep(for: .milliseconds(450))) != nil else { return }
                m.grupo.explicando = true; m.grupo.buscada = false
            }
        }
    }
}

/// Cuánto queda y qué toca ahora. Nunca la lista de lo que falta: verlo entero le agobia.
struct TarjetaFinal: View {
    @Environment(Modelo.self) var m
    let f: Final
    var body: some View {
        let color = f.dias <= 14 ? Tono.examen : Tono.plazo
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.snappy) { m.asignatura = f.asignatura }
            } label: {
                HStack(spacing: 14) {
                    Anillo(valor: 1 - Double(f.dias) / 45, color: color, grosor: 7) {
                        VStack(spacing: -3) {
                            Text("\(f.dias)").font(.system(size: 22, weight: .bold).monospacedDigit())
                            Text(f.dias == 1 ? "día" : "días").font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 66, height: 66)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(f.nombre).font(.system(size: 16, weight: .semibold)).lineLimit(2)
                        Text([Fechas.corta(f.fecha), f.hora].filter { !$0.isEmpty }.joined(separator: " · ")).font(.callout)
                            .foregroundStyle(.secondary)
                        if !f.donde.isEmpty { Text(f.donde).font(.callout).foregroundStyle(.secondary).lineLimit(1).help(f.donde) }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(SinEstilo()).help("Ver la asignatura: qué nota necesitas y sus temas").accessibilityLabel(
                "Final de \(f.nombre), en \(f.dias) días")
            if !f.toca.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lo siguiente").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(f.toca).font(.callout.weight(.medium)).lineLimit(3).fixedSize(horizontal: false, vertical: true).help(f.toca)
                    if !f.cuando.isEmpty { Text(Texto.mayuscula(f.cuando)).font(.caption).foregroundStyle(.secondary) }
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) { ForEach(f.acciones) { BotonAccion(a: $0).buttonStyle(BotonPanel()) } }
        }
        .padding(18).frame(maxWidth: .infinity, minHeight: f.toca.isEmpty ? 0 : 210, alignment: .topLeading).carta(color)
    }
}

/// Lo estudiado esta semana, con Claude y en papel. Lo que cuenta es el total de cada día, no la hora.
struct SemanaDeEstudio: View {
    @Environment(Modelo.self) var m
    @State private var papel: [String: Int] = [:]
    private static let alto: CGFloat = 96
    var body: some View {
        let dias = m.dia.semanaDeEstudio(m.ahora, papel: papel, hoy: m.estudiadoHoy)
        let total = dias.reduce(0) { $0 + $1.hecho }, tope = max(120, dias.map { max($0.hecho, $0.previsto) }.max() ?? 0),
            bien = dias.filter(\.cumplido).count
        let salen = m.examen.lista.reduce(0) { $0 + $1.sabidas }
        if total > 0 || dias.contains(where: { $0.previsto > 0 }) {
            Tarjeta(titulo: "Tu semana de estudio", nota: "con Claude y en papel") {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(total > 0 ? Fechas.duracion(total) : "Lista para empezar").font(.system(size: 26, weight: .bold))
                    Text(frase(total, bien)).font(.callout).foregroundStyle(.secondary)
                }
                HStack(alignment: .bottom, spacing: 10) { ForEach(dias) { d in columna(d, tope) } }
                HStack(spacing: 16) {
                    if dias.contains(where: { $0.previsto > 0 }) { muestra(1, "Hecho"); muestra(0.18, "En tu calendario") }
                    Spacer(minLength: 0)
                    if salen > 0 {
                        Text(con: "🧠 \(salen) \(salen == 1 ? "pregunta de examen que ya te sale" : "preguntas de examen que ya te salen")")
                            .font(.callout)
                    }
                }
            }
            .task(id: m.enPapel) { papel = Reloj.porDia() }
            .task { if m.examen.lista.isEmpty { await m.examen.mirar() } }
        }
    }
    private func frase(_ total: Int, _ bien: Int) -> String {
        if bien > 0 { return "esta semana · \(bien) \(bien == 1 ? "día completo" : "días completos")" }
        if total > 0 { return "esta semana" }
        return (m.dia.pendiente(m.ahora, papel: m.papelHoy)?.evento ?? m.dia.proximoEstudio(m.ahora)).map { "Lo primero: \($0.titulo)" }
            ?? ""
    }
    private func columna(_ d: DiaDeEstudio, _ tope: Int) -> some View {
        let h = { (n: Int) in n == 0 ? 0 : max(4, Self.alto * CGFloat(n) / CGFloat(tope)) },
            barra = UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
        return VStack(spacing: 5) {
            Text(d.hecho > 0 ? Fechas.duracion(d.hecho) : d.previsto > 0 ? Fechas.duracion(d.previsto) : " ").font(
                .caption.monospacedDigit()
            ).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(d.hecho > 0 ? .primary : .secondary)
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    barra.fill(Tono.estudio.opacity(0.18)).frame(height: h(d.previsto))
                    barra.fill(Tono.estudio).frame(height: h(d.hecho))
                }
                .frame(maxWidth: 34).frame(height: max(h(d.previsto), h(d.hecho)), alignment: .bottom)
                Rectangle().fill(Tono.linea).frame(height: 1)
            }
            Text(Texto.mayuscula(String(Fechas.diaSemana(d.fecha).prefix(3))) + (d.cumplido ? " ✓" : "")).font(
                .caption.weight(d.esHoy ? .bold : .regular)
            ).foregroundStyle(d.esHoy ? .primary : .secondary)
        }
        .frame(maxWidth: .infinity, minHeight: Self.alto + 44, alignment: .bottom).contentShape(.rect).help(ayuda(d))
        .accessibilityElement(children: .ignore).accessibilityLabel(ayuda(d))
    }
    private func ayuda(_ d: DiaDeEstudio) -> String {
        ([
            Texto.mayuscula(Fechas.larga(d.fecha)) + (d.hecho > 0 ? ": \(Fechas.duracion(d.hecho))" : ""),
            d.previsto > 0 ? "Puesto: \(Fechas.duracion(d.previsto))" : "",
        ] + d.que).filter { !$0.isEmpty }.joined(separator: "\n")
    }
    private func muestra(_ o: Double, _ t: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: Estilo.radio(3)).fill(Tono.estudio.opacity(o)).frame(width: 11, height: 11);
            Text(t).font(.caption).foregroundStyle(.secondary)
        }.accessibilityHidden(true)
    }
}

struct Asignaturas: View {
    @Environment(\.movil) var movil
    @Environment(Modelo.self) var m
    private func frase(_ a: Asignatura) -> String { a.frase(sinExamen: !m.dia.finales.contains { $0.asignatura == a.id }) }
    var body: some View {
        Tarjeta(titulo: "Cómo llevas cada asignatura", nota: movil ? "tócalas" : "toca una para ver qué nota necesitas") {
            VStack(spacing: 2) {
                ForEach(m.dia.asignaturas) { a in
                    Button {
                        withAnimation(.snappy) { m.asignatura = a.id }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(a.nombre).font(.system(size: 14, weight: .medium))
                                Spacer(minLength: 8)
                                Text(frase(a)).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                                Text(a.media.map(Texto.coma) ?? "–").font(.system(size: 15, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(
                                        a.media.map { $0 >= 5 ? AnyShapeStyle(Tono.personal) : AnyShapeStyle(Tono.examen) }
                                            ?? AnyShapeStyle(.tertiary)
                                    ).frame(width: 34, alignment: .trailing)
                            }
                            HStack(spacing: 10) {
                                let t = Double(max(1, a.total))
                                Barrita(trozos: [
                                    (Double(a.verde) / t, Tono.personal), (Double(a.amarillo) / t, Tono.plazo),
                                    (Double(a.rojo) / t, Tono.examen),
                                ])
                                Text(
                                    a.total == 0
                                        ? "sin mapa de estudio"
                                        : a.verde == 0 ? "" : a.verde == 1 ? "1 ya te sale" : "\(a.verde) ya te salen"
                                ).font(.caption).foregroundStyle(.secondary).frame(width: 110, alignment: .trailing)
                            }
                            if a.sinApuntes > 0 {
                                Text(con: "📝 \(a.sinApuntes) \(a.sinApuntes == 1 ? "clase" : "clases") sin apuntes").font(.caption)
                                    .foregroundStyle(Tono.examen)
                            }
                        }
                        .padding(.vertical, 9)
                    }
                    .buttonStyle(BotonFila()).accessibilityLabel("\(a.nombre): \(frase(a))")
                    if a.id != m.dia.asignaturas.last?.id { Raya() }
                }
            }
            HStack(spacing: 14) {
                Semaforo(.green, "me sale solo"); Semaforo(.yellow, "lo entiendo, pero no me sale"); Semaforo(.red, "no lo entiendo")
            }.font(.caption).foregroundStyle(.secondary)
        }
    }
}
