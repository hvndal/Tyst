import SwiftUI
import TystDesign

/// Local only. Numbers were checked against each organisation's own site on
/// 2026-12-27 (PT, IT, MX, JP and KR on 2026-12-28, some against a government
/// page); re-check them before every release.
struct CrisisLine {
    let region: String
    let name: String
    let number: String

    static let all: [CrisisLine] = [
        .init(region: "US", name: "988 Suicide & Crisis Lifeline", number: "988"),
        .init(region: "CA", name: "9-8-8 Suicide Crisis Helpline", number: "988"),
        .init(region: "GB", name: "Samaritans", number: "116 123"),
        .init(region: "IE", name: "Samaritans", number: "116 123"),
        .init(region: "AU", name: "Lifeline", number: "13 11 14"),
        .init(region: "NZ", name: "1737 Need to talk?", number: "1737"),
        .init(region: "FR", name: "3114", number: "3114"),
        .init(region: "ES", name: "Línea 024", number: "024"),
        .init(region: "DE", name: "TelefonSeelsorge", number: "0800 111 0 111"),
        .init(region: "NL", name: "113 Zelfmoordpreventie", number: "113"),
        .init(region: "SE", name: "Mind Självmordslinjen", number: "90101"),
        .init(region: "NO", name: "Mental Helse", number: "116 123"),
        .init(region: "BR", name: "CVV", number: "188"),
        .init(region: "PT", name: "Linha Nacional de Prevenção do Suicídio", number: "1411"),
        .init(region: "IT", name: "Telefono Amico Italia", number: "02 2327 2327"),
        .init(region: "MX", name: "Línea de la Vida", number: "800 911 2000"),
        .init(region: "JP", name: "よりそいホットライン", number: "0120-279-338"),
        .init(region: "KR", name: "자살예방상담전화", number: "109"),
    ]
}

struct HelpView: View {
    @State private var showsSupport = false

    var body: some View {
        List {
            Section("Good to know") {
                Text("Tyst is a wellness sound app. It is not medical care and does not replace seeing a professional.")
            }
            Section("See a doctor if") {
                Label("Your hearing drops suddenly", systemImage: "exclamationmark.circle")
                Label("The ringing is only on one side", systemImage: "exclamationmark.circle")
                Label("It beats or whooshes like a pulse", systemImage: "exclamationmark.circle")
                Label("You feel dizzy or have ear pain", systemImage: "exclamationmark.circle")
            }
            Section("Listening with care") {
                Text("Keep it comfortable. Quieter than your ringing is fine. Stop if anything feels sharp or tiring.")
            }
            Section {
                Button("Support if you are struggling") { showsSupport = true }
            }
        }
        .navigationTitle("Help")
        .sheet(isPresented: $showsSupport) { SupportSheet() }
    }
}

struct SupportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var lines: [CrisisLine] {
        let region = Locale.current.region?.identifier ?? "US"
        return CrisisLine.all.filter { $0.region == region }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Ringing ears can be hard to live with. If you feel unable to cope or are thinking about harming yourself, talk to someone now.")
                    Text("If you are in immediate danger, call your local emergency number.")
                }
                if lines.isEmpty {
                    Section {
                        Link("Find a helpline near you", destination: URL(string: "https://findahelpline.com")!)
                    }
                } else {
                    Section("Near you") {
                        ForEach(lines, id: \.name) { line in
                            Button {
                                let digits = line.number.filter(\.isNumber)
                                if let url = URL(string: "tel:\(digits)") { openURL(url) }
                            } label: {
                                Text(verbatim: "\(line.name) · \(line.number)")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Support")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
