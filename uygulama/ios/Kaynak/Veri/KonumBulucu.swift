import CoreLocation
import Foundation

/// Telefonun konum servisiyle tek seferlik konum. Ana iş parçacığında kurulur ve kullanılır, sonuç da orada gelir.
final class KonumBulucu: NSObject, CLLocationManagerDelegate {
    enum Izin { case sorulmadi, verildi, kapali }

    /// Kişi izin penceresini yanıtladı ya da izin Ayarlar'dan değişti.
    var izinDegisti: () -> Void = {}

    private let servis = CLLocationManager()
    private var sonuc: ((Konum?) -> Void)?
    private var enIyi: CLLocation?
    private var zamanAsimi: DispatchWorkItem?

    private static let ESKIME: TimeInterval = 10 * 60
    /// Ölçüm bundan keskinse beklenmez, metre.
    private static let YETER = 200.0

    #if DEBUG
    /// Yalnız deneme derlemesinde: servise sorulmadan verilecek yer. İç nil "izin yok" demektir.
    var deneme: Konum??
    #endif

    override init() {
        super.init()
        servis.delegate = self
        servis.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// Yaklaşık konum izni de yeter.
    var izin: Izin {
        #if DEBUG
        if let d = deneme { return d == nil ? .sorulmadi : .verildi }
        #endif
        switch servis.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: return .verildi
        case .notDetermined: return .sorulmadi
        default: return .kapali
        }
    }

    func izinIste() { servis.requestWhenInUseAuthorization() }

    /// Son bilinen konum 10 dakikadan yeniyse onu, değilse tek ölçümü verir. Süre içinde sonuç çıkmazsa ya da izin yoksa nil.
    /// `sonuc` bir kez ve her zaman sonradan çağrılır; yeni `bul` ya da `iptal` eskisini susturur.
    func bul(sure: TimeInterval = 8, _ sonuc: @escaping (Konum?) -> Void) {
        iptal()
        self.sonuc = sonuc
        #if DEBUG
        if let d = deneme { sonraBitir(d); return }
        #endif
        guard izin == .verildi else { sonraBitir(nil); return }
        if let l = servis.location, yeterli(l) { sonraBitir(konum(l)); return }
        let olay = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.bitir(self.enIyi.map { self.konum($0) })
        }
        zamanAsimi = olay
        DispatchQueue.main.asyncAfter(deadline: .now() + sure, execute: olay)
        servis.startUpdatingLocation()
    }

    /// Ekran kapanırken çağrılır; bekleyen sonuç artık gelmez.
    func iptal() {
        zamanAsimi?.cancel()
        zamanAsimi = nil
        servis.stopUpdatingLocation()
        sonuc = nil
        enIyi = nil
    }

    private func sonraBitir(_ k: Konum?) {
        let olay = DispatchWorkItem { [weak self] in self?.bitir(k) }
        zamanAsimi = olay
        DispatchQueue.main.async(execute: olay)
    }

    private func bitir(_ k: Konum?) {
        let f = sonuc
        iptal()
        f?(k)
    }

    private func konum(_ l: CLLocation) -> Konum { Konum(enlem: l.coordinate.latitude, boylam: l.coordinate.longitude) }

    private func gecerli(_ l: CLLocation) -> Bool {
        l.horizontalAccuracy >= 0 && abs(l.timestamp.timeIntervalSinceNow) <= KonumBulucu.ESKIME
    }

    /// Kişi yalnız yaklaşık konuma izin verdiyse daha keskini gelmez, beklenmez.
    private func yeterli(_ l: CLLocation) -> Bool {
        gecerli(l) && (l.horizontalAccuracy <= KonumBulucu.YETER || servis.accuracyAuthorization == .reducedAccuracy)
    }

    // --- CLLocationManagerDelegate ---

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard sonuc != nil else { return }
        for l in locations where gecerli(l) {
            if let e = enIyi, e.horizontalAccuracy <= l.horizontalAccuracy { continue }
            enIyi = l
        }
        if let e = enIyi, yeterli(e) { bitir(konum(e)) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Geçici hatada servis denemeyi sürdürür, süre dolunca sonuç yine bildirilir.
        if (error as? CLError)?.code == .denied { if sonuc != nil { bitir(nil) } }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { izinDegisti() }
}
