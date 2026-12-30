import Foundation

extension Liste {
    /// Şu an nöbette olanlar. Bitiş anı nöbete dahil değildir: 08:30'da biten eczane tam 08:30'da kapalıdır.
    func acik(_ simdi: Date) -> [Eczane] {
        eczaneler.filter { $0.baslangic <= simdi && simdi < $0.bitis }
    }

    /// Nöbeti henüz başlamamış olanlar, ilk başlayacak önce.
    func baslayacak(_ simdi: Date) -> [Eczane] {
        eczaneler.filter { simdi < $0.baslangic && $0.baslangic < $0.bitis }
            .kararliSirali { karsilastir($0.baslangic, $1.baslangic) }
    }

    /// Listenin görünüşünün kendiliğinden değişeceği ilk an: en yakın nöbet başlangıcı ya da bitişi.
    func sonrakiDegisim(_ simdi: Date) -> Date? {
        var ilk: Date?
        for e in eczaneler {
            for an in [e.baslangic, e.bitis] where an > simdi {
                if let i = ilk { ilk = min(i, an) } else { ilk = an }
            }
        }
        return ilk
    }
}
