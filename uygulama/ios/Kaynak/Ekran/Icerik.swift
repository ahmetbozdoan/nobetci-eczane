import Foundation

/// Ana ekranın kartında ne yazacağı.
enum AnaIcerik: Equatable {
    /// En yakın eczane ve sıradakiler. `notVar`: kimse nöbette değil, ilk nöbetler gösteriliyor.
    case enYakin(baslik: String, eczaneler: [Yakin], notVar: Bool)
    /// İlçe seçili: uzaklık yok, hepsi mahalle sırasıyla.
    case hepsi(baslik: String, eczaneler: [Yakin])
    case mesaj(baslik: String, metin: String?, dugmeler: [Dugme])
}

enum Dugme: Equatable {
    case tekrarDene, eDevlet, yerSec, konumumuKullan, konumumuTekrarBul

    var yazi: String {
        switch self {
        case .tekrarDene: return Yazilar.tekrarDene
        case .eDevlet: return Yazilar.eDevlet
        case .yerSec: return Yazilar.yerSec
        case .konumumuKullan: return Yazilar.konumumuKullan
        case .konumumuTekrarBul: return Yazilar.konumumuTekrarBul
        }
    }

    var simge: String {
        switch self {
        case .tekrarDene: return "arrow.clockwise"
        case .eDevlet: return "arrow.up.right.square"
        case .yerSec: return "magnifyingglass"
        case .konumumuKullan, .konumumuTekrarBul: return "location.fill"
        }
    }
}

enum PanelHali { case gorunenler, liste, eczane }

/// Panelde görünecek liste. `bos`: hiç açık eczane yokken gösterilecek en yakın eczane.
/// `otuzVar`: sonunda en yakın 30 eczaneye geçen satır durur.
struct PanelListesi: Equatable {
    var baslik = ""
    var alt: String?
    var acik: [Yakin] = []
    var sonra: [Yakin] = []
    var bos: Eczane?
    var listeYok = false
    var otuzVar = false
}
