import Foundation
import MapKit

/// Araçla uzaklığı verir. `gelen`: hedeflerin sırasıyla yanıtlar, yolu bulunamayan nil; `tamam` değilse sonrası sorulamadı.
/// Sonuç ana iş parçacığında bir kez gelir.
typealias YolSoran = (_ istek: YolDefteri.Istek, _ sonuc: @escaping (_ gelen: [Yol?], _ tamam: Bool) -> Void) -> Void

/// Araçla uzaklıkları Apple'ın harita servisinden sorar. Kişinin yeri yol hesabı için yalnız bu isteklerle telefondan çıkar.
/// Servis tek seferde tek hedef yanıtlar; hedefler sırayla sorulur, böylece sınıra takılınca kalanı boşuna istenmez.
@MainActor
final class AppleYolServisi {
    private var suren: MKDirections?

    func sor(_ istek: YolDefteri.Istek, _ sonuc: @escaping ([Yol?], Bool) -> Void) { sonraki(istek, [], sonuc) }

    private func sonraki(_ istek: YolDefteri.Istek, _ gelen: [Yol?], _ sonuc: @escaping ([Yol?], Bool) -> Void) {
        guard gelen.count < istek.hedefler.count else {
            suren = nil
            sonuc(gelen, true)
            return
        }
        let r = MKDirections.Request()
        r.source = AppleYolServisi.oge(istek.basvuru)
        r.destination = AppleYolServisi.oge(istek.hedefler[gelen.count])
        r.transportType = .automobile
        let d = MKDirections(request: r)
        suren = d
        d.calculateETA { yanit, hata in
            // Yanıtın hangi iş parçacığında geldiği belgede yazmaz.
            DispatchQueue.main.async {
                var yeni = gelen
                if let y = yanit {
                    yeni.append(Yol(km: y.distance / 1000, saniye: y.expectedTravelTime))
                    self.sonraki(istek, yeni, sonuc)
                } else if AppleYolServisi.yolYok(hata) {
                    yeni.append(nil)
                    self.sonraki(istek, yeni, sonuc)
                } else {
                    self.suren = nil
                    sonuc(gelen, false)
                }
            }
        }
    }

    private static func oge(_ k: Konum) -> MKMapItem {
        MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: k.enlem, longitude: k.boylam)))
    }

    /// Bu hedefe yol yok; servis çalışıyor, sıradakine geçilir.
    private static func yolYok(_ hata: Error?) -> Bool {
        guard let h = hata as? MKError else { return false }
        return h.code == .directionsNotFound || h.code == .placemarkNotFound
    }
}
