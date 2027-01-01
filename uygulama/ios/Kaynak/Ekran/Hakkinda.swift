import SwiftUI

struct Hakkinda: View {
    @EnvironmentObject private var model: Model

    private var surum: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                SimgeDugme(simge: "chevron.left", okunur: Yazilar.geri) { model.hakkinda(false) }
                Text(Yazilar.hakkinda).baslik(22).solda()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Yazilar.hakkindaUcretsiz).acikYazi().solda().padding(.top, 8)
                    bolum(Yazilar.hakkindaResmiBaslik, Yazilar.hakkindaResmi)
                    bolum(Yazilar.hakkindaKaynakBaslik, Yazilar.hakkindaKaynak)
                    bolum(Yazilar.hakkindaKonumBaslik, Yazilar.hakkindaKonum)
                    Toggle(isOn: Binding(get: { model.aracla }, set: { model.araclaDegisti($0) })) { Text(Yazilar.aracAnahtari).kalin().solda() }
                        .tint(.kirmizi)
                        .padding(.vertical, 8)
                    Text(Yazilar.aracAnahtariNot).ikincil().solda()
                    Text(Yazilar.hakkindaBolge).metin().solda().padding(.top, 12)
                    YaziDugme(yazi: Yazilar.gizlilik) { model.adresAc(GIZLILIK) }.padding(.leading, -8)
                    bolum(Yazilar.hakkindaHaritaBaslik, Yazilar.hakkindaHarita)
                    YaziDugme(yazi: Yazilar.osmLisansi) { model.adresAc(OSM_LISANSI) }.padding(.leading, -8)
                    Text(Yazilar.surum(surum)).ikincil().solda().padding(.top, 18)
                }
                .padding(.horizontal, Olcu.kenar)
                .padding(.bottom, 24)
                .frame(maxWidth: Olcu.enCokEn)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .accessibilityAction(.escape) { model.hakkinda(false) }
        .accessibilityAddTraits(.isModal)
    }

    @ViewBuilder private func bolum(_ baslik: String, _ metin: String) -> some View {
        Text(baslik).kalin().solda().accessibilityAddTraits(.isHeader).padding(.top, 22)
        Text(metin).metin().solda().padding(.top, 4)
    }
}
