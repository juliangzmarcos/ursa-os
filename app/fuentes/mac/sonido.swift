// sonido.swift — lluvia, chimenea u olas para estudiar. No son grabaciones: se hacen aquí, a partir de ruido, sin descargar nada.
import AVFoundation

/// Hace el sonido muestra a muestra. Lo llama el hilo del audio: ni reserva memoria ni espera a nadie.
final class Ruido {
    enum Tipo: String, CaseIterable, Identifiable {
        case lluvia = "Rain"
        case chimenea = "Fireplace"
        case olas = "Waves"
        var id: String { rawValue }
        var icono: String {
            switch self {
            case .lluvia: "cloud.rain";
            case .chimenea: "flame";
            case .olas: "water.waves"
            }
        }
    }
    var tipo: Tipo, volumen: Float = 1  // al que va, poco a poco: ni empieza ni acaba de golpe
    private let hz: Float
    private var ahora: Float = 0, semilla: UInt32 = 0x9E37_79B9, grave: Float = 0, medio: Float = 0, golpe: Float = 0, fase: Float = 0
    init(_ t: Tipo, hz: Double = 44100) { tipo = t; self.hz = Float(hz) }

    private func azar() -> Float {
        semilla ^= semilla << 13; semilla ^= semilla >> 17; semilla ^= semilla << 5; return Float(semilla) / Float(UInt32.max) * 2 - 1
    }
    func siguiente() -> Float {
        let b = azar()
        grave += 0.02 * (b - grave); medio += 0.22 * (b - medio)
        ahora += (volumen - ahora) * 1.6 / hz
        var x: Float
        switch tipo {
        case .lluvia:  // un fondo suave y gotas sueltas
            if abs(azar()) < 26 / hz { golpe = 0.10 + 0.12 * abs(azar()) }
            golpe *= 0.9965; x = (medio - grave) * 0.30 + golpe * medio
        case .chimenea:  // el fuego por debajo y los chasquidos de la leña
            if abs(azar()) < 5 / hz { golpe = 0.15 + 0.5 * abs(azar()) }
            golpe *= 0.991; x = grave * 1.15 + golpe * (b * 0.35 + medio * 0.5)
        case .olas:  // vienen y se van cada nueve segundos
            fase += 1 / (hz * 9); if fase > 1 { fase -= 1 }
            let o = 0.5 - 0.5 * cos(fase * 2 * .pi)
            x = (medio * 0.30 + grave * 0.75) * (0.14 + 0.86 * o * o)
        }
        x *= ahora
        return max(-0.9, min(0.9, x))
    }
}

@MainActor final class Sonar {
    static let aqui = Sonar()
    private var motor: AVAudioEngine?, ruido: Ruido?, vez = 0
    var mudo = false  // para las pruebas
    var parado: Bool { motor == nil }
    var suena: Ruido.Tipo? { motor == nil ? nil : ruido?.volumen == 0 ? nil : ruido?.tipo }

    /// nil lo apaga, bajando en un par de segundos.
    func poner(_ t: Ruido.Tipo?) {
        vez += 1
        guard let t else {
            ruido?.volumen = 0
            let v = vez
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                MainActor.assumeIsolated { if let self, self.vez == v { self.motor?.stop(); self.motor = nil; self.ruido = nil } }
            }
            return
        }
        if let r = ruido, motor?.isRunning == true { r.tipo = t; r.volumen = 1; return }
        let m = AVAudioEngine(), hz = 44100.0, r = Ruido(t, hz: hz)
        guard let f = AVAudioFormat(standardFormatWithSampleRate: hz, channels: 1) else { return }
        let nodo = AVAudioSourceNode(format: f) { _, _, n, lista in
            let l = UnsafeMutableAudioBufferListPointer(lista)
            guard let p = l.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            for i in 0..<Int(n) { p[i] = r.siguiente() }
            return noErr
        }
        m.attach(nodo); m.connect(nodo, to: m.mainMixerNode, format: f)
        if mudo { m.mainMixerNode.outputVolume = 0 }
        do { try m.start(); motor = m; ruido = r } catch { motor = nil; ruido = nil }
    }
}
