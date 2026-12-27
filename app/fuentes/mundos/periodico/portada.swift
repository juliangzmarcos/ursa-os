// portada.swift — la portada del Periódico: el titular es lo de ahora, la entradilla cuenta el resto del día, y la foto es de dónde estás.
import SwiftUI

struct PortadaDelDia: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    @AppStorage("hoySin") private var sin = ""
    @State private var ancho: CGFloat = 900
    var body: some View {
        let tres = ancho >= 960, dos = ancho >= 680
        ScrollView {
            Group {
                if tres {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(alignment: .leading, spacing: 20) {
                            Agenda(); PartesDeHoy([.cuenta], estrecha: true)
                        }.frame(width: ancho * 0.225)
                        filete
                        VStack(alignment: .leading, spacing: 20) {
                            Noticion(ancho: ancho * 0.45); PartesDeHoy([.orden, .colocar], estrecha: false);
                            Barra(pista: "Letters to the editor")
                        }.frame(maxWidth: .infinity)
                        filete
                        VStack(alignment: .leading, spacing: 20) {
                            PartesDeHoy([.espera, .atras, .estudio, .promesa, .noticias], estrecha: true); Clasificados()
                        }.frame(width: ancho * 0.25)
                    }
                } else if dos {
                    VStack(alignment: .leading, spacing: 20) {
                        Noticion(ancho: ancho - 60)
                        HStack(alignment: .top, spacing: 0) {
                            VStack(alignment: .leading, spacing: 20) {
                                Agenda(); PartesDeHoy([.orden, .cuenta, .colocar], estrecha: true)
                            }.frame(maxWidth: .infinity)
                            filete
                            VStack(alignment: .leading, spacing: 20) {
                                PartesDeHoy([.espera, .atras, .estudio, .promesa, .noticias], estrecha: true); Clasificados()
                            }.frame(maxWidth: .infinity)
                        }
                        Barra(pista: "Letters to the editor")
                    }
                } else {
                    VStack(alignment: .leading, spacing: 20) {
                        if movil { Cabecero(ancho: 560); Doble() }
                        Noticion(ancho: ancho - 40); Barra(pista: "Letters to the editor");
                        PartesDeHoy([.espera, .atras, .estudio, .orden], estrecha: true); Agenda();
                        PartesDeHoy([.promesa, .cuenta, .noticias, .colocar], estrecha: true); Clasificados()
                    }
                }
            }.padding(.horizontal, movil ? 18 : 28).padding(.top, movil ? 8 : 18).padding(.bottom, 34).frame(maxWidth: 1420).frame(
                maxWidth: .infinity)
        }
        .mide($ancho)
    }
    private var filete: some View { Rectangle().fill(Tono.tinta.opacity(0.45)).frame(width: 0.7).padding(.horizontal, 19) }
}

/// La noticia del día.
private struct Noticion: View {
    @Environment(Modelo.self) var m
    @Environment(\.movil) var movil
    let ancho: CGFloat
    var body: some View {
        let a = LoDeArriba(m), e = m.dia.conHora(m.ahora).first { $0.inicio <= m.ahora && m.ahora < $0.fin }, noche = Estilo.noche(m.ahora),
            sala = Sala.de(e?.tipo, noche: noche)
        VStack(alignment: .leading, spacing: 12) {
            Text(a.grande).font(.system(size: min(64, max(38, ancho / 9)), weight: .black, design: .serif)).kerning(-1.8).lineSpacing(-6)
                .lineLimit(3).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
            if !a.detalle.isEmpty {
                Text(a.detalle).font(.system(size: 20, design: .serif)).italic().fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 5) {
                FotoDeTrama(clave: "\(sala)-\(noche)-\(Tono.acento)", paso: 3.7) {
                    EscenaDeSala(sala: sala, quien: m.dia.disfraz(m.ahora), noche: noche, ahora: m.ahora)
                }
                .frame(height: min(290, ancho * 0.50)).overlay { Rectangle().strokeBorder(Tono.tinta, lineWidth: 0.8) }
                Text(
                    "\(e.map { "\($0.titulo), today at \(Fechas.hora(m.ahora))" } ?? "How things stand at \(Fechas.hora(m.ahora))"). Photo: UrsaOS"
                ).font(.system(size: 12, design: .serif)).italic().foregroundStyle(.secondary)
            }
            AvisosDeHoy()
            let fila =
                movil ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
            fila {
                Entradilla(texto: LoDeArriba.cronica(m)).frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    m.hacer(a.accion)
                } label: {
                    Text(a.accion.texto)
                }.buttonStyle(BotonPanel(fuerte: true)).fixedSize()
            }
        }
    }
}

/// El primer párrafo, con su capitular.
private struct Entradilla: View {
    let texto: String
    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Text(texto.prefix(1)).font(.system(size: 55, weight: .black, design: .serif)).foregroundStyle(Tono.acento).padding(.top, -13)
                .padding(.bottom, -14).accessibilityHidden(true)
            Text(texto.dropFirst()).font(.system(size: 15.5, design: .serif)).lineSpacing(2.5).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .ignore).accessibilityLabel(texto)
    }
}

/// Las citas de hoy, como los programas de la tele.
private struct Agenda: View {
    @Environment(Modelo.self) var m
    @AppStorage("hoySin") private var sin = ""
    var body: some View {
        let hoy = m.dia.conHora(m.ahora), l = hoy.isEmpty ? m.dia.conHora(m.ahora.addingTimeInterval(86400)) : hoy
        let quedan = Dictionary(m.dia.pendientes(m.ahora, papel: m.papelHoy).map { ($0.evento.id, $0.minutos) }) { a, _ in a }
        if !l.isEmpty, !ParteDeHoy.quitadas(sin).contains(.dia) {
            Tarjeta(titulo: hoy.isEmpty ? "Tomorrow" : "Agenda") {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(l) { e in
                        let ahora = !hoy.isEmpty && e.inicio <= m.ahora && m.ahora < e.fin, pasada = !hoy.isEmpty && e.fin <= m.ahora,
                            q = hoy.isEmpty ? nil : quedan[e.id]
                        ConFicha(SinEstilo()) {
                            e.ficha
                        } etiqueta: {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(Fechas.hora(e.inicio)).font(.system(size: 14, weight: .bold, design: .serif).monospacedDigit()).frame(
                                    width: 44, alignment: .trailing)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(e.titulo).font(.system(size: 14.5, weight: ahora ? .heavy : .medium, design: .serif))
                                        .strikethrough(pasada && q == nil).fixedSize(horizontal: false, vertical: true)
                                    let s = [
                                        ahora ? "right now" : "", q.map { ahora ? "" : "\(Fechas.duracion($0)) left" } ?? "", e.detalle,
                                        e.lugar,
                                    ].filter { !$0.isEmpty }.joined(separator: ", ")
                                    if !s.isEmpty {
                                        Text(s).font(.system(size: 12.5, design: .serif)).italic().foregroundStyle(
                                            ahora || q != nil ? AnyShapeStyle(Tono.acento) : AnyShapeStyle(.secondary)
                                        ).fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                Spacer(minLength: 0)
                            }.padding(.vertical, 6).opacity(pasada && q == nil ? 0.5 : 1)
                        }
                        if e.id != l.last?.id { Raya() }
                    }
                }
            }
        }
    }
}

/// Los atajos, como los anuncios por palabras.
private struct Clasificados: View {
    @Environment(\.movil) var movil
    var body: some View { VStack(alignment: .leading, spacing: 20) { PartesDeHoy([.claude, .atajos, .entrada], estrecha: true) } }
}
