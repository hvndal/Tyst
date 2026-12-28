import PDFKit
import SwiftUI
import TystCore
import TystDesign

/// The one place exact figures appear.
struct AudiologistReport: View {
    let profile: EarProfile
    static let page = CGSize(width: 612, height: 792)

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Tyst sound-match sheet").font(Theme.Typography.title)
            Text("Created \(profile.created.formatted(date: .long, time: .shortened))")
                .font(Theme.Typography.caption)
            row("Left ear note", notes(profile.leftCenters))
            row("Right ear note", notes(profile.rightCenters))
            row("Cut width", profile.width == .half ? String(localized: "1/2 octave") : String(localized: "1 octave"))
            row("Match level", String(format: "%.0f dBFS", profile.matchLevel))
            row("Match confidence", "\(Int(profile.confidence * 100))%")
            Text("Quiet-point chart (dB relative to full scale)").font(Theme.Typography.heading)
            chart.frame(height: 220)
            table
            Spacer()
            Text("Tyst is a wellness app. These figures come from consumer headphones at an uncalibrated level. They are not a clinical measurement.")
                .font(Theme.Typography.micro)
        }
        .foregroundStyle(Theme.Colors.ink)
        .padding(Theme.Spacing.xxl)
        .frame(width: Self.page.width, height: Self.page.height, alignment: .topLeading)
        .background(Theme.Colors.paper)
        .environment(\.colorScheme, .light)
    }

    private func notes(_ values: [Double]) -> String {
        values.isEmpty ? String(localized: "none") : values.map { "\(Int($0.rounded())) Hz" }.joined(separator: ", ")
    }

    private func row(_ name: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(name).font(Theme.Typography.bodyStrong)
            Spacer()
            Text(value).font(Theme.Typography.body)
        }
    }

    private var chart: some View {
        Canvas { context, size in
            let x = { (f: Double) in log2(f / 250) / log2(12000.0 / 250) * (size.width - 20) + 10 }
            let y = { (level: Double) in (level + 60) / 48 * (size.height - 20) + 10 }
            for level in stride(from: -60.0, through: -12, by: 12) {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y(level)))
                line.addLine(to: CGPoint(x: size.width, y: y(level)))
                context.stroke(line, with: .color(Theme.Colors.inkFaint))
                context.draw(Text("\(Int(level))").font(Theme.Typography.chartLabel), at: CGPoint(x: 12, y: y(level) - 6))
            }
            for (thresholds, mark) in [(profile.leftThresholds, "X"), (profile.rightThresholds, "O")] {
                var path = Path()
                for (i, t) in thresholds.enumerated() {
                    let p = CGPoint(x: x(t.frequency), y: y(t.level))
                    if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    context.draw(Text(mark).font(Theme.Typography.chartMark), at: p)
                }
                context.stroke(path, with: .color(Theme.Colors.ink), style: StrokeStyle(lineWidth: 1, dash: mark == "O" ? [4] : []))
            }
        }
        .border(Theme.Colors.inkFaint)
    }

    private var table: some View {
        Grid(alignment: .leading, horizontalSpacing: Theme.Spacing.l) {
            GridRow { Text("Note"); Text("Left (X)"); Text("Right (O)") }.font(Theme.Typography.bodyStrong)
            ForEach(profile.leftThresholds, id: \.frequency) { t in
                GridRow {
                    Text("\(Int(t.frequency)) Hz")
                    Text(String(format: "%.0f dBFS", t.level))
                    Text(Levels.threshold(at: t.frequency, in: profile.rightThresholds)
                        .map { String(format: "%.0f dBFS", $0) } ?? "-")
                }
                .font(Theme.Typography.caption)
            }
        }
    }

    @MainActor static func render(_ profile: EarProfile) -> URL? {
        let url = URL.temporaryDirectory.appendingPathComponent("Tyst-sound-match.pdf")
        var box = CGRect(origin: .zero, size: page)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        ImageRenderer(content: AudiologistReport(profile: profile)).render { _, draw in
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
        }
        context.closePDF()
        return url
    }
}

struct ReportFile: Identifiable {
    let url: URL
    var id: URL { url }
}

struct ReportPreview: View {
    @Environment(\.dismiss) private var dismiss
    let file: ReportFile

    var body: some View {
        NavigationStack {
            SheetViewer(url: file.url)
                .navigationTitle("For Your Audiologist")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                    ToolbarItem(placement: .primaryAction) { ShareLink(item: file.url) }
                }
        }
    }
}

private struct SheetViewer: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(url: url)
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {}
}
