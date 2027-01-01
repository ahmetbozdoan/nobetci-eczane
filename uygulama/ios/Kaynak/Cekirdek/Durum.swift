import Foundation

/// Eski nöbet bitmiş, yenisi gelmemiş. `bekleniyor` değilse liste alınamamış sayılır.
struct ListeYok: Equatable {
    let bekleniyor: Bool
    let eDevlet: Bool
    /// Kaynaklar bu ilin listesini hiç vermiyor; beklemek ya da yeniden denemek işe yaramaz.
    var ilKapali = false
}

/// Ana ekranın liste varken gösterebileceği haller.
enum AnaDurum: Equatable {
    /// Şu an açık olanlar. `yerinDisinda`: seçilen ilçede nöbetçi yok, bunlar ona en yakın olanlar.
    case acik([Yakin], yerinDisinda: Bool)
    case baslayacak([Yakin])
    case listeYok(ListeYok)

    /// Başvuru noktasının cevabı; liste beklenirken boş.
    var eczaneler: [Yakin] {
        switch self {
        case .acik(let l, _): return l
        case .baslayacak(let l): return l
        case .listeYok: return []
        }
    }
}

/// Bundan uzaktaki açık eczane "en yakın" diye gösterilmeden önce kişinin kendi ilinin listesine bakılır, km.
private let CEVRE_KM = 25.0

/// Son güncelleme bundan yeniyse liste "bekleniyor" sayılır, saniye.
private let TAZE: TimeInterval = 26 * 3600

extension Array where Element == Eczane {
    /// `yer`deki nöbetçi sayısı. İlinden hiç kayıt yoksa nil: liste yoktur, "nöbetçi yok" demek yanlış olur.
    func yerdekiSayi(_ yer: Yer) -> Int? {
        let kod = Yazi.sade(yer.il)
        return contains { $0.il == kod } ? filter { yer.icerir($0) }.count : nil
    }
}

/// Yer listesinde bulunmayan KKTC, bütün olarak seçilebilir.
let KKTC = Yer(tur: .il, ad: "KKTC", ilce: nil, il: "KKTC", merkez: Konum(enlem: 35.19, boylam: 33.36),
               kutu: Kutu(guney: 34.95, bati: 32.25, kuzey: 35.75, dogu: 34.65))

extension Liste {
    /// Kendi ilinin listesine bakmak gerekiyor mu? Gerekmiyorsa il hiç hesaplanmaz.
    func ilGerekli(_ simdi: Date, _ nereden: Konum) -> Bool {
        iller.contains { !$0.varMi } || !acik(simdi).contains { e in
            guard let k = e.konum else { return false }
            return uzaklik(nereden, k) <= CEVRE_KM
        }
    }

    /// `nereden`: kişinin yeri ya da onun yerine seçilen mahalle. Yoksa `yer` seçilen il ya da ilçedir ve km gösterilmez.
    /// `ilKodu`: `nereden`'in ili, bilinmiyorsa nil.
    func anaDurum(_ simdi: Date, nereden: Konum?, yer: Yer?, ilKodu: String?) -> AnaDurum {
        let acik = self.acik(simdi)
        let sonra = self.baslayacak(simdi)
        let kod = ilKodu ?? yer.map { Yazi.sade($0.il) }
        let yok = AnaDurum.listeYok(listeYok(simdi, kod))
        // Komşu ilin eczanesi, kendi ilinin listesi bilinmeyen kişiye "en yakın" diye gösterilmez.
        if kapali(kod) { return yok }

        guard let nereden = nereden else {
            guard let yer = yer else { return yok }
            let icinde = acik.filter { yer.icerir($0) }
            if !icinde.isEmpty { return .acik(mahalleSirasi(icinde), yerinDisinda: false) }
            let sonrakiler = sonra.filter { yer.icerir($0) }
            if !sonrakiler.isEmpty { return .baslayacak(mahalleSirasi(sonrakiler)) }
            if acik.isEmpty || !(acik + sonra).contains(where: { $0.il == kod }) { return yok }
            return .acik(yakinlar(acik, yer.merkez).map { Yakin($0.eczane, km: nil) }, yerinDisinda: true)
        }

        let yakinAcik = yakinlar(acik, nereden)
        let enYakin = yakinAcik.first?.km
        if let km = enYakin, km <= CEVRE_KM { return .acik(yakinAcik, yerinDisinda: false) }

        // Konumu olmayan il (KKTC): uzaklık bilinmez ama liste bellidir.
        let ilinAcigi = acik.filter { $0.il == kod }
        let ilinSonrasi = sonra.filter { $0.il == kod }
        if !ilinAcigi.isEmpty && ilinAcigi.allSatisfy({ $0.konum == nil }) { return .acik(mahalleSirasi(ilinAcigi), yerinDisinda: false) }

        let yakinSonra = yakinlar(sonra, nereden)
        if let km = yakinSonra.first?.km, km <= CEVRE_KM { return .baslayacak(yakinSonra) }
        if !ilinSonrasi.isEmpty && ilinSonrasi.allSatisfy({ $0.konum == nil }) { return .baslayacak(mahalleSirasi(ilinSonrasi)) }

        if kod != nil && ilinAcigi.isEmpty && ilinSonrasi.isEmpty { return yok }
        if enYakin != nil { return .acik(yakinAcik, yerinDisinda: false) }
        if !yakinSonra.isEmpty { return .baslayacak(yakinSonra) }
        return yok
    }

    private func kapali(_ il: String?) -> Bool { iller.contains { $0.kod == il && !$0.varMi } }

    private func listeYok(_ simdi: Date, _ il: String?) -> ListeYok {
        if kapali(il) { return ListeYok(bekleniyor: false, eDevlet: false, ilKapali: true) }
        let son = iller.first { $0.kod == il }?.guncellendi ?? olusturuldu
        return ListeYok(bekleniyor: simdi.timeIntervalSince(son) < TAZE, eDevlet: il != "kktc")
    }

    /// Haritada bakılan `yer` için: oranın ilinde süren ya da başlayacak nöbet hiç yoksa liste daha gelmemiştir.
    /// `ilKodu` bilinmiyorsa il, biten nöbetler dahil en yakın eczaneninkidir. Liste varsa nil.
    func eksik(_ simdi: Date, yer: Konum, ilKodu: String?) -> (il: String, durum: ListeYok)? {
        var il = ilKodu
        if il == nil {
            var enAz = Double.greatestFiniteMagnitude
            for e in eczaneler {
                guard let k = e.konum else { continue }
                let u = uzaklik(yer, k)
                if u < enAz { enAz = u; il = e.il }
            }
        }
        guard let kod = il else { return nil }
        if eczaneler.contains(where: { $0.il == kod && simdi < $0.bitis }) { return nil }
        return (kod, listeYok(simdi, kod))
    }
}

/// Uzaklığın yanıltacağı yerde (il, ilçe) sıra ilçe ve mahalle adına göredir. Mahallesi bilinmeyen sonda durur.
func mahalleSirasi(_ l: [Eczane]) -> [Yakin] {
    let satirlar = l.map { (eczane: $0, mahalle: Yazi.mahalle($0)) }
    return satirlar.kararliSirali { a, b in
        let ilce = turkceSira(a.eczane.ilce, b.eczane.ilce)
        if ilce != .orderedSame { return ilce }
        switch (a.mahalle, b.mahalle) {
        case (nil, .some): return .orderedDescending
        case (.some, nil): return .orderedAscending
        case (.some(let x), .some(let y)):
            let m = turkceSira(x, y)
            if m != .orderedSame { return m }
        case (nil, nil): break
        }
        return turkceSira(a.eczane.ad, b.eczane.ad)
    }
    .map { Yakin($0.eczane, km: nil) }
}
