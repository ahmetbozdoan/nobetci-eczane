import UIKit

/// Haritadaki bir işaretin çizimi. `kayma`: çizimin ortasının, işaret ettiği yere göre konumu.
struct EtiketGorseli {
    let resim: UIImage
    let kayma: CGPoint
}

enum EtiketTuru: Hashable {
    case nokta
    case hap(String)
    case kume(Int)
    /// Nöbeti sonra başlayacak eczane.
    case sonra
    /// En yakın ya da seçili eczane: noktası ve dolu hapı.
    case one(yazi: String, buyuk: Bool, acik: Bool, yon: Yon)
    case ben
    /// Seçilen mahalle.
    case igne
}

/// Haritadaki etiketlerin çizimleri. Aynı etiket bir kez çizilir.
@MainActor
final class Etiket {
    private var hazir: [EtiketTuru: EtiketGorseli] = [:]

    func gorsel(_ t: EtiketTuru) -> EtiketGorseli {
        if let g = hazir[t] { return g }
        // Her km için ayrı görsel birikmesin.
        if hazir.count > 400 { hazir.removeAll() }
        let g = ciz(t)
        hazir[t] = g
        return g
    }

    private static func yaziTipi(_ buyuk: Bool) -> UIFont { UIFont.systemFont(ofSize: buyuk ? 23 : 19, weight: .heavy) }

    /// Dolu hapın gölgesiz boyu.
    static func olcu(_ yazi: String, _ buyuk: Bool) -> Hap {
        let en = (yazi as NSString).size(withAttributes: [.font: yaziTipi(buyuk)]).width
        return Hap(en: Double(en) + (buyuk ? 34 : 28), boy: buyuk ? 44 : 37)
    }

    private func ciz(_ t: EtiketTuru) -> EtiketGorseli {
        switch t {
        case .nokta: return daire(yaricap: 5.5, dolgu: Renk.kirmizi, cizgi: .white, kalinlik: 2)
        case .sonra: return daire(yaricap: 5.5, dolgu: .white, cizgi: Renk.ikincil, kalinlik: 2.5)
        case .ben: return ben()
        case .hap(let yazi): return hap(yazi, CGFloat(kucukHapEni(yazi)))
        case .kume(let n): return hap("\(n) eczane", CGFloat(kumeEni(n)))
        case .igne: return igne()
        case .one(let yazi, let buyuk, let acik, let yon): return one(yazi, buyuk, acik, yon)
        }
    }

    private func resim(_ en: CGFloat, _ boy: CGFloat, _ f: (CGContext) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: en, height: boy)).image { f($0.cgContext) }
    }

    private func daireCiz(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ renk: UIColor) {
        c.setFillColor(renk.cgColor)
        c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    private func daire(yaricap: CGFloat, dolgu: UIColor, cizgi: UIColor, kalinlik: CGFloat) -> EtiketGorseli {
        let r = yaricap + kalinlik
        let g = resim(2 * r, 2 * r) { c in
            daireCiz(c, r, r, r, cizgi)
            daireCiz(c, r, r, yaricap, dolgu)
        }
        return EtiketGorseli(resim: g, kayma: .zero)
    }

    private func ben() -> EtiketGorseli {
        let g = resim(40, 40) { c in
            daireCiz(c, 20, 20, 20, Renk.mavi.withAlphaComponent(0.16))
            daireCiz(c, 20, 20, 10.5, .white)
            daireCiz(c, 20, 20, 7, Renk.mavi)
        }
        return EtiketGorseli(resim: g, kayma: .zero)
    }

    private func yaz(_ yazi: String, _ font: UIFont, _ renk: UIColor, ortada r: CGRect) {
        let ozellik: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: renk]
        let b = (yazi as NSString).size(withAttributes: ozellik)
        (yazi as NSString).draw(at: CGPoint(x: r.midX - b.width / 2, y: r.midY - b.height / 2), withAttributes: ozellik)
    }

    /// Kırmızı çerçeveli beyaz hap, noktanın tam üstünde.
    private func hap(_ yazi: String, _ en: CGFloat) -> EtiketGorseli {
        let g = resim(en, 28) { _ in
            let r = CGRect(x: 1.25, y: 1.25, width: en - 2.5, height: 25.5)
            let yol = UIBezierPath(roundedRect: r, cornerRadius: 12.75)
            UIColor.white.setFill()
            yol.fill()
            Renk.kirmizi.setStroke()
            yol.lineWidth = 2.5
            yol.stroke()
            yaz(yazi, UIFont.systemFont(ofSize: 15, weight: .bold), Renk.kirmiziKoyu, ortada: r)
        }
        return EtiketGorseli(resim: g, kayma: .zero)
    }

    private func one(_ yazi: String, _ buyuk: Bool, _ acik: Bool, _ yon: Yon) -> EtiketGorseli {
        let olcu = Etiket.olcu(yazi, buyuk)
        let govde = olcu.govde(yon)
        let tum = olcu.yer(yon)
        // Gölgenin payı.
        let pay = 5.0
        let sol = min(tum.sol, -Hap.NOKTA) - pay
        let ust = min(tum.ust, -Hap.NOKTA) - pay
        let en = max(tum.sag, Hap.NOKTA) + pay - sol
        let boy = max(tum.alt, Hap.NOKTA) + pay - ust
        let renk = acik ? Renk.kirmizi : Renk.ikincil
        let g = resim(CGFloat(en), CGFloat(boy)) { c in
            daireCiz(c, CGFloat(-sol), CGFloat(-ust), 7.5, .white)
            daireCiz(c, CGFloat(-sol), CGFloat(-ust), 5.5, renk)
            let r = CGRect(x: govde.sol - sol, y: govde.ust - ust, width: olcu.en, height: olcu.boy)
            c.saveGState()
            c.setShadow(offset: CGSize(width: 0, height: 1.5), blur: 3.5, color: UIColor.black.withAlphaComponent(0.4).cgColor)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: r, cornerRadius: r.height / 2).fill()
            c.restoreGState()
            let ic = r.insetBy(dx: 2.5, dy: 2.5)
            renk.setFill()
            UIBezierPath(roundedRect: ic, cornerRadius: ic.height / 2).fill()
            yaz(yazi, Etiket.yaziTipi(buyuk), .white, ortada: r)
        }
        return EtiketGorseli(resim: g, kayma: CGPoint(x: sol + en / 2, y: ust + boy / 2))
    }

    /// Koyu iğne. Ucu çizimde (18, 42) noktasındadır.
    private func igne() -> EtiketGorseli {
        let g = resim(36, 44) { c in
            let yol = UIBezierPath()
            yol.move(to: CGPoint(x: 18, y: 42))
            yol.addCurve(to: CGPoint(x: 5, y: 17), controlPoint1: CGPoint(x: 14, y: 34), controlPoint2: CGPoint(x: 5, y: 28))
            yol.addArc(withCenter: CGPoint(x: 18, y: 17), radius: 13, startAngle: .pi, endAngle: 2 * .pi, clockwise: true)
            yol.addCurve(to: CGPoint(x: 18, y: 42), controlPoint1: CGPoint(x: 31, y: 28), controlPoint2: CGPoint(x: 22, y: 34))
            yol.close()
            yol.lineJoinStyle = .round
            yol.lineWidth = 4
            c.saveGState()
            c.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: UIColor.black.withAlphaComponent(0.33).cgColor)
            UIColor.white.setStroke()
            yol.stroke()
            c.restoreGState()
            Renk.metin.setFill()
            yol.fill()
            daireCiz(c, 18, 17, 5, .white)
        }
        return EtiketGorseli(resim: g, kayma: CGPoint(x: 0, y: -20))
    }
}
