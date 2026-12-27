// barra.swift — la Osa en la barra de arriba. Antes la ponía SwiftBar y al pulsarla cargaba una web, por eso tardaba; ahora es
// de la app y sale al momento. Al lado, solo si hace falta: los minutos del reloj de estudiar o la hora de algo urgente.
import AppKit
import SwiftUI

enum Icono {
    /// La Osa Mayor, en negro sobre transparente: macOS la pinta del color de la barra. Las estrellas, los días con algo hecho (osa.swift).
    static func osa(_ encendidas: [Bool]) -> NSImage {
        let t = CGSize(width: 32, height: 17),
            i = NSImage(size: t, flipped: true) { _ in
                let p = Osa.puntos, x0 = p.map(\.x).min()!, x1 = p.map(\.x).max()!, y0 = p.map(\.y).min()!, y1 = p.map(\.y).max()!
                let e = min((t.width - 5) / (x1 - x0), (t.height - 5) / (y1 - y0)), dx = (t.width - e * (x1 - x0)) / 2,
                    dy = (t.height - e * (y1 - y0)) / 2
                let q = p.map { CGPoint(x: dx + ($0.x - x0) * e, y: dy + ($0.y - y0) * e) }
                let l = NSBezierPath()
                l.move(to: q[0]); q.dropFirst().forEach { l.line(to: $0) }; l.line(to: q[3])
                l.lineWidth = 0.9; NSColor.black.withAlphaComponent(0.6).setStroke(); l.stroke()
                for (i, c) in q.enumerated() {
                    let si = encendidas.indices.contains(i) && encendidas[i], r: CGFloat = si ? 2.1 : 1.25
                    NSColor.black.withAlphaComponent(si ? 1 : 0.75).setFill()
                    NSBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)).fill()
                }
                return true
            }
        i.isTemplate = true
        i.accessibilityDescription = "UrsaOS"
        return i
    }
}

/// El icono y su ventanita, que está siempre hecha: al pulsar solo hay que enseñarla.
@MainActor final class EnLaBarra: NSObject {
    private let m: Modelo, ventanita = NSPopover()
    private var icono: NSStatusItem?, vigia: Task<Void, Never>?, conCupo = false

    init(_ m: Modelo, _ a: Avisador) {
        self.m = m
        super.init()
        let v = MiniVista(cerrar: { [weak self] in self?.ventanita.performClose(nil) }, abrir: { a.abrirVentana?() })
        let c = NSHostingController(rootView: v.modifier(ConEstilo()).environment(m).environment(a).environment(\.locale, Fechas.es))
        c.sizingOptions = [.preferredContentSize]
        ventanita.contentViewController = c
        ventanita.behavior = .transient
        ventanita.animates = false
        UserDefaults.standard.register(defaults: ["enLaBarra": true])
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.ponerOQuitar() }  // llega siempre en el hilo principal
        }
        ponerOQuitar()
    }
    private func ponerOQuitar() {
        let si = UserDefaults.standard.bool(forKey: "enLaBarra")
        if si, icono == nil {
            let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            i.button?.imagePosition = .imageLeading
            i.button?.target = self
            i.button?.action = #selector(pulsar)
            icono = i
            escribir()
        } else if !si, let i = icono {
            NSStatusBar.system.removeStatusItem(i); icono = nil
        }
        vigilarCupo()
        if conCupo != UserDefaults.standard.bool(forKey: "cupoEnLaBarra") { conCupo.toggle(); titular() }
    }
    static func texto(_ m: Modelo) -> String {
        if let e = m.enExamen, e.fin == nil { return "📝 " + Fechas.duracion(e.quedan(m.ahora)) }
        if let r = m.reloj { return "\(r.fase == .estudio ? "" : "☕ ")\(r.quedan(m.ahora)) min" }
        if let u = m.dia.urgente(m.ahora) { return u }
        return UserDefaults.standard.bool(forKey: "cupoEnLaBarra") ? m.cupo?.corto ?? "" : ""
    }
    /// Lo de al lado, que se reescribe solo cuando cambia algo del modelo.
    private func escribir() {
        guard let b = icono?.button else { return }
        withObservationTracking {
            titular()
            b.image = Icono.osa(m.estrellas); b.toolTip = "UrsaOS. " + OsaDeLaSemana.dice(m.estrellas)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.escribir() }
        }
    }
    private func titular() { let t = Self.texto(m); icono?.button?.title = t.isEmpty ? "" : " " + t }
    @objc func pulsar() {
        guard let b = icono?.button else { return }
        if ventanita.isShown { ventanita.performClose(nil); return }
        ventanita.show(relativeTo: b.bounds, of: b, preferredEdge: .minY)
        NSApp.activate()
        ventanita.contentViewController?.view.window?.makeKey()
        m.leer(); Task { await m.mirarCupo() }
    }
    /// Con el cupo a la vista en la barra, se vuelve a mirar cada diez minutos. Si no, solo al abrir la ventanita.
    private func vigilarCupo() {
        let si = icono != nil && UserDefaults.standard.bool(forKey: "cupoEnLaBarra")
        if !si {
            vigia?.cancel(); vigia = nil
        } else if vigia == nil {
            vigia = Task { [weak m] in
                while !Task.isCancelled { await m?.mirarCupo(); try? await Task.sleep(for: .seconds(605)) }
            }
        }
    }
}

struct MiniVista: View {
    @Environment(Modelo.self) var m
    var cerrar: () -> Void = {}, abrir: () -> Void = {}
    var body: some View {
        let d = m.dia, t = d.titular(m.ahora, papel: m.papelHoy), cosas = m.porOrden.filter { !$0.pasada(m.ahora) }.prefix(4)
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Texto.mayuscula(Fechas.larga(m.ahora))).font(.callout.weight(.medium)).opacity(0.85)
                Text(t.0).font(.rotulo(20, .bold)).lineLimit(2).minimumScaleFactor(0.8)
                if !t.1.isEmpty { Text(t.1).font(.callout).opacity(0.9).lineLimit(2) }
            }
            .foregroundStyle(Estilo.ficha.sobreDibujo).padding(14).padding(.trailing, Estilo.conOsos ? 54 : 0).frame(
                maxWidth: .infinity, alignment: .leading
            )
            .overlay(alignment: .bottomTrailing) {
                OsoAsomado(ahora: m.ahora, quien: d.disfraz(m.ahora)).frame(width: 58).padding(.trailing, 12)
            }
            .background { Portada(ahora: m.ahora) }.clipShape(.rect(cornerRadius: Estilo.radio(14)))
            Barra(compacta: true)
            if let s = m.mensaje { Text(s).font(.callout).foregroundStyle(.secondary) }
            if let h = m.hecho {
                HStack {
                    Text("✓ \(h.titulo)").lineLimit(1); Spacer();
                    Button("Undo") { Task { await m.deshacer() } }.buttonStyle(BotonMini())
                }.font(.callout)
            }
            Estudio(compacto: true)
            if !cosas.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(cosas.enumerated()), id: \.element.id) { i, c in
                        HStack(spacing: 9) {
                            Text("\(i + 1)").font(.callout.weight(.semibold).monospacedDigit()).foregroundStyle(
                                i == 0 ? Tono.acento : .secondary
                            ).frame(width: 12)
                            Text(c.titulo).lineLimit(1).help(c.por)
                            Spacer(minLength: 0)
                            Casilla(titulo: c.titulo, fichero: c.fichero, id: c.idHecho, color: Tono.personal)
                        }
                    }
                }
                .padding(14).carta(radio: 14)
            }
            if !d.sesiones.isEmpty {
                Button {
                    ventana(.hoy)
                } label: {
                    HStack {
                        Text(
                            con:
                                "🙋 \(d.sesiones.prefix(2).map(\.titulo).joined(separator: " and ")) \(d.sesiones.count == 1 ? "is" : "are") waiting for you"
                        ).lineLimit(1); Spacer(minLength: 0)
                    }
                }.fila().font(.callout)
            }
            FilaDelCupo()
            HStack(spacing: 8) {
                BotonAccion(a: .queHago).buttonStyle(BotonPanel())
                BotonAccion(a: .organizador).buttonStyle(BotonPanel())
            }
            HStack(spacing: 8) {
                Button("Open UrsaOS") { ventana(m.seccion) }.buttonStyle(BotonPanel(fuerte: true))
                Button {
                    m.ponerDiscreto(!m.discreto)
                } label: {
                    Image(systemName: m.discreto ? "eye" : "eyeglasses")
                }.buttonStyle(BotonPanel()).frame(width: 58).help(
                    m.discreto ? "Show everything again" : "Private mode: hides personal things so you can show your screen"
                ).accessibilityLabel(m.discreto ? "Turn off private mode" : "Private mode")
            }
        }
        .padding(14).frame(width: 350).background(Tono.fondo)
    }
    private func ventana(_ s: Modelo.Seccion) { cerrar(); m.seccion = s; abrir(); NSApp.activate() }
}
