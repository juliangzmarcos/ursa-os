// avisos.swift — los avisos, cómo va UrsaOS por dentro (plegado) y los ajustes.
import SwiftUI

struct VistaAvisos: View {
    @Environment(Modelo.self) var m
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Titulo("Alerts")
                CuandoAviso()
                if !m.dia.correo.isEmpty { CorreoDeHoy(correo: m.dia.correo) }
                if !m.avisos.isEmpty || m.dia.correo.isEmpty {
                    Text("Latest").font(.system(size: 14, weight: .semibold)).foregroundStyle(.secondary).padding(.top, 4)
                }
                if m.avisos.isEmpty && m.dia.correo.isEmpty {
                    Tarjeta(color: Tono.personal) {
                        HStack(spacing: 14) {
                            Emoji(e: "🌿", color: Tono.personal, lado: 42);
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Nothing to look at").font(.system(size: 15, weight: .semibold));
                                Text("Everything’s in its place.").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                ForEach(Aviso.sinRepetir(m.avisos).prefix(20)) { a in
                    Tarjeta {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(con: a.titulo).font(.system(size: 15, weight: .semibold))
                                Text(a.texto).foregroundStyle(.secondary).textSelection(.enabled).fixedSize(
                                    horizontal: false, vertical: true)
                            }
                            Spacer()
                            Text(Fechas.cal.isDate(a.cuando, inSameDayAs: m.ahora) ? Fechas.hora(a.cuando) : Fechas.corta(a.cuando)).font(
                                .caption
                            ).foregroundStyle(.tertiary)
                        }
                        if a.tipo == "cierre" && Fechas.cal.isDate(a.cuando, inSameDayAs: m.ahora) {
                            Button(con: "🌙 End the day") { m.hacer(.cierre) }.buttonStyle(BotonMini(color: Tono.acento))
                        }
                        if a.tipo == "roto" && a.texto.contains("ursa-os") {
                            Button(con: "🐻 Fix it with Claude") { Claude.abrir("proyectos/ursa-os", a.titulo) }.buttonStyle(
                                BotonMini(color: Tono.plazo))
                        }
                    }
                }
                PorDentro()
            }
            .padding(24).frame(maxWidth: 900).frame(maxWidth: .infinity)
        }
    }
}

/// Lo que ha visto en el correo de hoy y cambia algo. No avisa: está aquí para cuando se mire.
struct CorreoDeHoy: View {
    let correo: [Correo]
    var body: some View {
        Tarjeta(titulo: "In today’s email") {
            ForEach(correo) { c in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "envelope").foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(con: c.asunto).fontWeight(.medium)
                        Text(c.que).foregroundStyle(.secondary).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

/// Qué le avisa y cuándo, con su interruptor al lado: lo que no le sirva se quita aquí mismo.
struct CuandoAviso: View {
    @Environment(Modelo.self) var m
    @Environment(Avisador.self) var a
    var body: some View {
        @Bindable var a = a
        let e = m.dia.estudio(m.ahora).first { $0.inicio > m.ahora }
        Tarjeta(titulo: "When I alert you") {
            if a.permiso == .sinPedir { Button("Turn on alerts") { a.pedir() }.buttonStyle(BotonPanel(fuerte: true)) }
            if a.permiso == .no {
                Label("They’re off in System Settings → Notifications → UrsaOS", systemImage: "bell.slash").foregroundStyle(
                    Tono.plazo)
            }
            fila("☀️", "Good morning", "When you open your Mac in the morning, with your day", $a.manana)
            Raya()
            fila(
                "📚", "When it’s time to study", e.map { "Today at \(Fechas.hora($0.inicio)): \($0.titulo)" } ?? "None left today",
                $a.estudio)
            Raya()
            fila("📬", "Urgent email and the end of the day", "And if something breaks that only you can fix", $a.deUrsa)
        }
    }
    private func fila(_ emoji: String, _ t: String, _ sub: String, _ si: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Emoji(e: emoji, color: Tono.acento, lado: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(t).fontWeight(.medium); Text(sub).font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 8)
            Toggle(t, isOn: si).toggleStyle(Interruptor()).labelsHidden()
        }
    }
}

/// Cómo va UrsaOS por dentro. Plegado: es para mirarlo cuando él quiera, no para agobiar.
struct PorDentro: View {
    @Environment(Modelo.self) var m
    @AppStorage("porDentro") private var abierto = false
    var body: some View {
        let d = m.dia
        Button {
            withAnimation(.snappy) { abierto.toggle() }
        } label: {
            Label("How UrsaOS is doing inside", systemImage: abierto ? "chevron.down" : "chevron.right").font(
                .system(size: 14, weight: .semibold)
            ).contentShape(.rect)
        }
        .buttonStyle(.plain).foregroundStyle(.secondary).padding(.top, 8)
        if abierto {
            Tarjeta(titulo: "What it does by itself") {
                ForEach(d.tareas) { t in
                    HStack {
                        Text(t.nombre); Spacer(); Text(t.cuando).foregroundStyle(.secondary);
                        Text(Fechas.lee(t.ultima).map(hace) ?? "nunca").foregroundStyle(.secondary).frame(width: 110, alignment: .trailing)
                    }.font(.callout)
                }
                if !d.latido.isEmpty {
                    Raya()
                    Text("This is what I noticed in the morning check. No hurry:").font(.callout).foregroundStyle(.secondary)
                    ForEach(d.latido.prefix(4), id: \.self) { l in Text("• " + l).font(.callout).lineLimit(3).help(l) }
                    Button(con: "🛠️ Look at it with Claude") { m.hacer(Accion(icono: "", texto: "", nombre: "latido")) }.buttonStyle(BotonMini())
                }
            }
            if !d.consumo.isEmpty {
                Tarjeta(titulo: "How much you use Claude", nota: "the last 7 days") {
                    let tope = Double(d.consumo.map(\.tokens).max() ?? 1)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(d.consumo) { x in
                            VStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: Estilo.radio(4)).fill(
                                    Fechas.cal.isDate(x.fecha, inSameDayAs: m.ahora) ? Tono.acento : Tono.acento.opacity(0.3)
                                ).frame(height: max(4, 64 * Double(x.tokens) / max(1, tope)))
                                Text(Fechas.diaSemana(x.fecha).prefix(1).uppercased()).font(.caption2).foregroundStyle(.secondary)
                            }
                            .help("\(Fechas.corta(x.fecha)): \(x.tokens / 1000)k tokens")
                        }
                    }
                    .frame(height: 84, alignment: .bottom)
                    if d.conClaude > 0 {
                        Text("Today, \(Fechas.duracion(d.conClaude)) with Claude").font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    private func hace(_ t: Date) -> String {
        let n = Fechas.dias(de: t, a: m.ahora)
        return n == 0 ? "today, \(Fechas.hora(t))" : n == 1 ? "yesterday" : "\(n) days ago"
    }
}

struct Ajustes: View {
    @Environment(Modelo.self) var m
    @Environment(Avisador.self) var a
    @AppStorage("enLaBarra") private var barra = true
    @AppStorage("cupoEnLaBarra") private var cupo = false
    @AppStorage("atajo") private var atajo = true
    @AppStorage("hoySin") private var sin = ""
    @AppStorage("aspecto") private var aspecto = Aspecto.auto.rawValue
    var body: some View {
        @Bindable var a = a
        Form {
            Section("Alerts") {
                Toggle("When it’s time to study", isOn: $a.estudio)
                Toggle("Good morning, with your day", isOn: $a.manana)
                Toggle("Urgent email, the end of the day and anything only you can fix", isOn: $a.deUrsa)
                if a.permiso == .no {
                    Text("They’re off in System Settings → Notifications → UrsaOS.").font(.callout).foregroundStyle(Tono.plazo)
                }
                if a.permiso == .sinPedir { Button("Turn on alerts") { a.pedir() } }
            }
            AjusteDeDentro()
            Section("Style") {
                ElegirEstilo()
                Picker("Background", selection: $aspecto) { ForEach(Aspecto.allCases) { Text($0.rawValue).tag($0.rawValue) } }.pickerStyle(
                    .segmented
                ).onChange(of: aspecto) { Aspecto.elegido.poner() }
            }
            Section("What shows in “Today”") {
                LazyVGrid(
                    columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(ParteDeHoy.allCases) { p in
                        Toggle(
                            p.rawValue,
                            isOn: Binding(get: { !ParteDeHoy.quitadas(sin).contains(p) }, set: { sin = ParteDeHoy.poner(sin, p, $0) })
                        ).toggleStyle(.checkbox)
                    }
                }
            }
            Section("Menu bar") {
                Toggle("The Bear, with anything urgent and the study clock", isOn: $barra)
                if barra { Toggle("And next to it, how much Claude you have left", isOn: $cupo) }
            }
            Section("From any app") {
                Toggle("Ask or note something by pressing \(Paleta.tecla)", isOn: $atajo)
                if Paleta.ocupado { Text("Another app already uses that shortcut.").font(.callout).foregroundStyle(Tono.plazo) }
            }
            AjusteDelIPhone()
            Section("When your Mac starts") {
                Toggle("Open UrsaOS", isOn: Binding(get: { a.alIniciar }, set: { a.ponerAlIniciar($0) }))
                if let f = a.falloInicio { Text(f).font(.callout).foregroundStyle(Tono.plazo) }
            }
        }
        .formStyle(.grouped).frame(width: 560, height: 760)
    }
}
