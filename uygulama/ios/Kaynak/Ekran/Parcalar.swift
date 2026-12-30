import SwiftUI

/// Ekranların ortak ölçüleri, pt. Android'deki dimens.xml ile aynı.
enum Olcu {
    static let kenar: CGFloat = 22
    static let dokunma: CGFloat = 48
    static let kose: CGFloat = 14
    /// Yazı sütununun en geniş hali.
    static let enCokEn: CGFloat = 600
}

/// Telefonun yazı boyutuyla büyüyen yazı.
private struct Harf: ViewModifier {
    @ScaledMetric private var boy: CGFloat
    private let kalinlik: Font.Weight

    init(_ boy: CGFloat, _ kalinlik: Font.Weight, _ olcek: Font.TextStyle) {
        _boy = ScaledMetric(wrappedValue: boy, relativeTo: olcek)
        self.kalinlik = kalinlik
    }

    func body(content: Content) -> some View { content.font(.system(size: boy, weight: kalinlik)) }
}

extension View {
    func harf(_ boy: CGFloat, _ kalinlik: Font.Weight = .regular, _ olcek: Font.TextStyle = .body) -> some View {
        modifier(Harf(boy, kalinlik, olcek))
    }

    func metin() -> some View { harf(18).foregroundColor(.metin) }
    func ikincil() -> some View { harf(16).foregroundColor(.ikincil) }
    func kalin() -> some View { harf(19, .bold).foregroundColor(.metin) }
    func baslik(_ boy: CGFloat = 27) -> some View { harf(boy, .heavy, .title).foregroundColor(.metin).accessibilityAddTraits(.isHeader) }
    /// "Nöbetçi, 08:30'a kadar"
    func acikYazi(_ boy: CGFloat = 18, _ renk: Color = .yesil) -> some View { harf(boy, .bold).foregroundColor(renk) }

    /// Sola yaslı, satır satır uzayan yazı; hiçbir yazı kesilmez.
    func solda() -> some View {
        multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Haritanın üstünde duran beyaz kart.
    func kart(_ kose: CGFloat = Olcu.kose) -> some View {
        background(RoundedRectangle(cornerRadius: kose, style: .continuous).fill(Color.white).shadow(color: .black.opacity(0.22), radius: 4, y: 1.5))
    }

    /// Yerleşen yüksekliği bildirir.
    func boyuOlc(_ f: @escaping (CGFloat) -> Void) -> some View {
        background(GeometryReader { g in
            Color.clear
                .onAppear { f(g.size.height) }
                .onChange(of: g.size.height) { f($0) }
        })
    }
}

struct Cizgi: View {
    var body: some View { Color.cizgi.frame(height: 1) }
}

/// Basılınca hafif solar.
struct Basilan: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.6 : 1) }
}

/// Basılan liste satırının zemini koyulaşır.
struct BasilanSatir: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(configuration.isPressed ? Color.soluk : Color.clear).contentShape(Rectangle())
    }
}

/// Ekranın en geniş düğmesi. `soluk`: ikinci sıradaki iş.
struct AnaDugme: View {
    let yazi: String
    let simge: String
    var soluk = false
    let eylem: () -> Void

    var body: some View {
        Button(action: eylem) {
            HStack(spacing: 10) {
                Image(systemName: simge).harf(20, .semibold).accessibilityHidden(true)
                Text(yazi).harf(21, .bold).multilineTextAlignment(.center)
            }
            .foregroundColor(soluk ? .kirmiziKoyu : .white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(RoundedRectangle(cornerRadius: Olcu.kose, style: .continuous).fill(soluk ? Color.soluk : Color.kirmizi))
        }
        .buttonStyle(Basilan())
    }
}

/// Zeminsiz, yalnız yazıdan oluşan düğme.
struct YaziDugme: View {
    let yazi: String
    var simge: String?
    var boy: CGFloat = Olcu.dokunma
    let eylem: () -> Void

    var body: some View {
        Button(action: eylem) {
            HStack(spacing: 6) {
                if let s = simge { Image(systemName: s).harf(17, .bold).accessibilityHidden(true) }
                Text(yazi).harf(18, .bold).multilineTextAlignment(.center)
            }
            .foregroundColor(.kirmiziKoyu)
            .padding(.horizontal, 8)
            .frame(minHeight: boy)
            .contentShape(Rectangle())
        }
        .buttonStyle(Basilan())
    }
}

/// Haritanın üstünde duran yazılı düğme.
struct HaritaDugme: View {
    let yazi: String
    let simge: String
    var simgeRengi: Color = .metin
    let eylem: () -> Void

    var body: some View {
        Button(action: eylem) {
            HStack(spacing: 8) {
                Image(systemName: simge).harf(16, .bold).foregroundColor(simgeRengi).accessibilityHidden(true)
                Text(yazi).harf(16, .bold).foregroundColor(.metin)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: Olcu.dokunma)
            .kart()
        }
        .buttonStyle(Basilan())
    }
}

/// Yalnız simgeli düğme; `okunur` ekran okuyucu içindir.
struct SimgeDugme: View {
    let simge: String
    let okunur: String
    var kartli = false
    let eylem: () -> Void

    var body: some View {
        Button(action: eylem) {
            Image(systemName: simge)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.metin)
                .frame(width: Olcu.dokunma, height: Olcu.dokunma)
                .background(RoundedRectangle(cornerRadius: Olcu.kose, style: .continuous).fill(kartli ? Color.white : Color.clear)
                    .shadow(color: .black.opacity(kartli ? 0.22 : 0), radius: 4, y: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(Basilan())
        .accessibilityLabel(okunur)
    }
}

/// "Yol tarifi al" ve "Eczaneyi ara". Yatay telefonda yan yana dururlar ki eczanenin adına yer kalsın.
struct IkiDugme: View {
    let eczane: Eczane
    let yanYana: Bool
    @EnvironmentObject private var model: Model

    var body: some View {
        if yanYana {
            HStack(spacing: 10) { yol; ara }.padding(.top, 12)
        } else {
            VStack(spacing: 10) { yol; ara }.padding(.top, 12)
        }
    }

    private var yol: some View {
        AnaDugme(yazi: Yazilar.yolTarifi, simge: "arrow.triangle.turn.up.right.diamond.fill") { model.yolTarifi(eczane) }
    }

    @ViewBuilder private var ara: some View {
        if eczane.tel != nil { AnaDugme(yazi: Yazilar.eczaneyiAra, simge: "phone.fill", soluk: true) { model.telefonEt(eczane) } }
    }
}

/// Listedeki eczane. `ilceli`: liste birden çok ilçeyi kapsıyor, ilçesi de yazılır. `olcu`: km'nin altındaki "kuş uçuşu" gibi söz.
struct EczaneSatiri: View {
    let y: Yakin
    let simdi: Date
    var acikYaz = true
    var ilceli = false
    var olcu: String?
    let eylem: () -> Void

    var body: some View {
        let e = y.eczane
        let yer = (ilceli ? e.ilce + ", " : "") + Yazi.mahalleSokak(e)
        let basladi = e.baslangic <= simdi
        let durum = basladi ? Yazi.acik(e, simdi) : Yazi.basliyor(e, simdi)
        Button(action: eylem) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Yazi.kisaAd(e)).kalin().solda()
                    Text(yer).ikincil().solda()
                    if acikYaz { Text(durum).acikYazi(16, basladi ? .yesil : .metin).solda() }
                }
                if let km = y.gosterilen {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(Yazi.km(km) + " km").kalin()
                        if let o = olcu { Text(o).harf(15).foregroundColor(.ikincil) }
                    }
                    .fixedSize()
                }
            }
            .padding(.vertical, 9)
            .frame(minHeight: 64)
        }
        .buttonStyle(BasilanSatir())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([e.ad, Yazilar.okunur(y), yer, durum].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { eylem() }
    }
}
