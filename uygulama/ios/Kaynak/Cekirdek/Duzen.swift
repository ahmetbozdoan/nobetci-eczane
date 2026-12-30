import Foundation

/// Haritadaki bir eczane. `no`: listedeki sırası, `yazi`: etiketinde yazacak km (bilinmiyorsa nil).
struct DuzenNoktasi {
    let no: Int
    let konum: Konum
    let yazi: String?
}

enum HaritaIsareti: Equatable {
    case nokta(no: Int)
    /// Etiketi sığan eczane.
    case hap(no: Int, yazi: String)
    /// Uzaktan bakınca birbirine giren eczaneler.
    case kume(merkez: Konum, adet: Int, kutu: Kutu)
}

/// Bu yakınlıktan sonra küme yoktur, her eczane ayrı noktadır.
let KUME_SONU = 10.0
private let KUME_YARICAPI = 48.0
private let KUME_EN_AZ = 4

func kucukHapEni(_ yazi: String) -> Double {
    switch yazi.count {
    case ...2: return 36
    case 3: return 41
    default: return 50
    }
}

func kumeEni(_ adet: Int) -> Double { adet < 10 ? 84 : (adet < 100 ? 93 : 103) }

/// Hangi eczanenin etiketle, hangisinin yalnız nokta olarak görüneceği. Eczane hiçbir zaman gizlenmez.
/// Etiketler çakışırsa listede önce gelen (yakın olan) kalır. `dolu`: öndeki hapların ve iğnenin yeri, haritanın sol üstüne göre.
func haritaDuzeni(_ noktalar: [DuzenNoktasi], kamera: Kamera, en: Double, boy: Double, dolu: [Oran]) -> [HaritaIsareti] {
    let pencere = Pencere(en, boy, 0, 0, en, boy)
    var sonuc: [HaritaIsareti] = []
    let yerler = noktalar.map { pencere.nokta(kamera, $0.konum) }
    var kalan = Array(noktalar.indices)
    var dolu = dolu

    if kamera.zoom < KUME_SONU {
        var kumede = [Bool](repeating: false, count: noktalar.count)
        for i in noktalar.indices where !kumede[i] {
            let uyeler = noktalar.indices.filter { j in
                !kumede[j] && hypot(yerler[j].x - yerler[i].x, yerler[j].y - yerler[i].y) <= KUME_YARICAPI
            }
            if uyeler.count < KUME_EN_AZ { continue }
            for j in uyeler { kumede[j] = true }
            let enlemler = uyeler.map { noktalar[$0].konum.enlem }
            let boylamlar = uyeler.map { noktalar[$0].konum.boylam }
            let merkez = Konum(enlem: enlemler.reduce(0, +) / Double(uyeler.count), boylam: boylamlar.reduce(0, +) / Double(uyeler.count))
            let kutu = Kutu(guney: enlemler.min() ?? merkez.enlem, bati: boylamlar.min() ?? merkez.boylam,
                            kuzey: enlemler.max() ?? merkez.enlem, dogu: boylamlar.max() ?? merkez.boylam)
            sonuc.append(.kume(merkez: merkez, adet: uyeler.count, kutu: kutu))
            let m = pencere.nokta(kamera, merkez)
            let yari = kumeEni(uyeler.count) / 2 + 1
            dolu.append(Oran(-yari, -15, yari, 15).kaydir(m.x, m.y))
        }
        kalan = kalan.filter { !kumede[$0] }
    }

    for i in kalan {
        let n = noktalar[i]
        let yer = yerler[i]
        // Ekranın epey dışındakine etiket yeri aranmaz; harita durunca yeniden hesaplanır.
        let yakinda = yer.x > -en / 2 && yer.x < en * 1.5 && yer.y > -boy / 2 && yer.y < boy * 1.5
        guard yakinda, let yazi = n.yazi else { sonuc.append(.nokta(no: n.no)); continue }
        let yari = kucukHapEni(yazi) / 2 + 1
        let kutu = Oran(-yari, -15, yari, 15).kaydir(yer.x, yer.y)
        if dolu.contains(where: { $0.kesisir(kutu) }) {
            sonuc.append(.nokta(no: n.no))
        } else {
            dolu.append(kutu)
            sonuc.append(.hap(no: n.no, yazi: yazi))
        }
    }
    return sonuc
}
