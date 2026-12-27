// cabecera.swift — lo de arriba de «Hoy» en la portada de serie: qué toca ahora, y la barra de apuntar o preguntar con su respuesta.
import SwiftUI

/// La cabecera con el dibujo del mundo detrás: en la portada de serie, en el iPhone y en la imagen del día (foto.swift).
struct Cabecera: View {
    @Environment(Modelo.self) var m: Modelo?
    @Environment(\.movil) var movil
    let dia: Dia, ahora: Date, tiempo: Tiempo?
    var accion: Accion?
    var body: some View {
        let t = dia.titular(ahora, papel: m?.papelHoy ?? 0), todo = dia.delDia(ahora).filter(\.todoElDia)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(Saludo.de(ahora)) · \(Fechas.larga(ahora))").opacity(0.9)
                Spacer()
                if let w = tiempo {
                    Label("\(w.min)°–\(w.max)°\(Persona.yo.ciudad.isEmpty ? "" : " en " + Persona.yo.ciudad)", systemImage: w.simbolo).help(
                        w.texto)
                }
            }.font(.callout.weight(.medium))
            Spacer(minLength: 22)
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(t.0).font(.rotulo(movil ? 25 : 30)).lineLimit(movil ? 3 : 2).minimumScaleFactor(0.7)
                    if !t.1.isEmpty { Text(t.1).font(.title3).opacity(0.92).lineLimit(2) }
                    if !todo.isEmpty {
                        Text(todo.map { Texto.partir($0.crudo).0 }.joined(separator: " · ")).font(.callout.weight(.medium)).lineLimit(1)
                            .padding(.top, 4)
                    }
                }
                Spacer(minLength: 0)
                if !movil { boton }
            }
            if movil { boton.padding(.top, 10) }  // al lado aplastaba el título
        }
        .foregroundStyle(Estilo.ficha.sobreDibujo).padding(20).frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .background { Portada(ahora: ahora) }.clipShape(.rect(cornerRadius: Estilo.radio(20)))
    }
    @ViewBuilder private var boton: some View {
        if let accion, let m {
            Button {
                m.hacer(accion)
            } label: {
                Text(con: "\(accion.icono) \(accion.texto)").font(.callout.weight(.semibold)).fixedSize().padding(.horizontal, 15).padding(
                    .vertical, 9
                )
                .foregroundStyle(Tono.fondo).background(Tono.tinta, in: .rect(cornerRadius: Estilo.radio(18))).contentShape(.rect)
            }
            .buttonStyle(SinEstilo())
        }
    }
}

/// Un solo hueco para apuntar y para preguntar. Si suena a pregunta, Intro se la hace a Claude; si no, la apunta.
struct Barra: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    var compacta = false, pista = "Apunta o pregunta…"
    @State private var texto = ""
    @FocusState private var dentro: Bool
    var body: some View {
        let pregunta = Texto.esPregunta(texto), pedir = Texto.esEncargo(texto) ? "Pedírselo" : "Preguntar"
        VStack(alignment: .leading, spacing: 10) {
            Mundos.yo.escribir(
                AnyView(
                    HStack(spacing: 10) {
                        TextField(compacta || movil ? pista : "Apunta algo al vuelo o pregúntame lo que quieras…", text: $texto)
                            .textFieldStyle(.plain)
                            .focused($dentro).onSubmit { va(pregunta) }
                        if !texto.isEmpty {
                            Button(pregunta ? pedir : "Apuntar") { va(pregunta) }.buttonStyle(BotonMini(color: Tono.acento))
                            if !compacta { Button(pregunta ? "Apuntar" : "Preguntar") { va(!pregunta) }.buttonStyle(BotonMini()) }
                        } else if !compacta && !movil {
                            Button {
                                m.buscando = true
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "magnifyingglass"); Text("Buscar"); Text("⌘K").foregroundStyle(.secondary)
                                }
                            }.buttonStyle(BotonMini())
                        }
                    }), simbolo: pregunta ? "bubble.left" : "pencil", activo: dentro, compacta: compacta)
            if let p = m.pensando {
                Respuesta(pregunta: p, x: nil)
            } else if let x = m.suelto ?? m.enHoy.flatMap({ id in m.charla.last { $0.id == id } }) {
                Respuesta(pregunta: x.el, x: x)
            }
        }
    }
    private func va(_ pregunta: Bool) {
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        if pregunta { texto = ""; Task { await m.preguntar(t) } } else { Task { if await m.apuntar(t) { texto = "" } } }
    }
}

struct Respuesta: View {
    @Environment(Modelo.self) var m
    let pregunta: String, x: Mensaje?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(pregunta).fontWeight(.semibold).lineLimit(2)
                Spacer()
                if x != nil {
                    Button {
                        m.enHoy = nil; m.suelto = nil
                    } label: {
                        Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    }.buttonStyle(.plain).help("Cerrar").accessibilityLabel("Cerrar la respuesta")
                }
            }
            if let x {
                Text(Texto.bonito(x.yo)).lineSpacing(2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                DeTuMac(x: x)
                Detras(x: x)
                Button("Seguir hablando ›") {
                    m.seccion = .claude; m.aLaVista?()
                }.buttonStyle(BotonMini())
            } else {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small); Text("Mirándolo…").foregroundStyle(.secondary)
                }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).carta(Tono.acento, radio: 14)
    }
}
