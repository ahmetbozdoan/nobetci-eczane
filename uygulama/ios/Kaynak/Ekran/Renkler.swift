import SwiftUI
import UIKit

/// Android'deki colors.xml ile aynı renkler. Koyu tema yoktur (Info.plist: UIUserInterfaceStyle Light).
enum Renk {
    static let kirmizi = renk(0xD0021B)
    static let kirmiziKoyu = renk(0xA30014)
    static let soluk = renk(0xF3E9EA)
    static let metin = renk(0x1D1D2B)
    static let ikincil = renk(0x50505F)
    static let yesil = renk(0x0A6B3D)
    static let altZemin = renk(0xF5F5F8)
    static let cizgi = renk(0xDCDCE4)
    static let mavi = renk(0x1A73E8)
    /// Harita gelene kadar duran zemin.
    static let haritaZemini = renk(0xF8F4F0)

    private static func renk(_ n: Int) -> UIColor {
        UIColor(red: CGFloat((n >> 16) & 0xFF) / 255, green: CGFloat((n >> 8) & 0xFF) / 255, blue: CGFloat(n & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    static let kirmizi = Color(uiColor: Renk.kirmizi)
    static let kirmiziKoyu = Color(uiColor: Renk.kirmiziKoyu)
    static let soluk = Color(uiColor: Renk.soluk)
    static let metin = Color(uiColor: Renk.metin)
    static let ikincil = Color(uiColor: Renk.ikincil)
    static let yesil = Color(uiColor: Renk.yesil)
    static let altZemin = Color(uiColor: Renk.altZemin)
    static let cizgi = Color(uiColor: Renk.cizgi)
    static let mavi = Color(uiColor: Renk.mavi)
}
