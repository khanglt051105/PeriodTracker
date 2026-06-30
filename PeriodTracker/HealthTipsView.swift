import SwiftUI
import WebKit

struct HealthTipsView: View {
    @State private var selectedTopic: HealthResource?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    tipsHeader

                    ForEach(HealthResource.Category.allCases) { category in
                        VStack(alignment: .leading, spacing: 10) {
                            Label(category.rawValue, systemImage: category.systemImage)
                                .font(.headline)

                            ForEach(HealthResource.resources.filter { $0.category == category }) { resource in
                                Button {
                                    selectedTopic = resource
                                } label: {
                                    HealthResourceRow(resource: resource)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Text("Educational resources do not replace advice from a qualified health professional.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .background(TipsBackground())
            .navigationTitle("Health Tips")
            .sheet(item: $selectedTopic) { resource in
                HealthArticleView(resource: resource)
            }
        }
    }

    private var tipsHeader: some View {
        ZStack(alignment: .bottomLeading) {
            Image("CalendarHero")
                .resizable()
                .scaledToFill()
                .frame(height: 190)
                .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.7)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("Trusted guidance")
                    .font(.title.bold())
                    .foregroundStyle(.white)
                Text("Pregnancy, ovulation, periods, fertility, and menopause.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding()
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct HealthResourceRow: View {
    let resource: HealthResource

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: resource.systemImage)
                .font(.title3)
                .foregroundStyle(resource.color)
                .frame(width: 42, height: 42)
                .background(resource.color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(resource.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(resource.source)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
    }
}

private struct HealthArticleView: View {
    @Environment(\.dismiss) private var dismiss
    let resource: HealthResource

    var body: some View {
        NavigationStack {
            WebPage(url: resource.url)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(resource.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                        }
                    }

                    ToolbarItem(placement: .topBarTrailing) {
                        Link(destination: resource.url) {
                            Image(systemName: "safari")
                        }
                    }
                }
        }
    }
}

private struct WebPage: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard webView.url != url else { return }
        webView.load(URLRequest(url: url))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {}
}

private struct HealthResource: Identifiable {
    enum Category: String, CaseIterable, Identifiable {
        case pregnancy = "Pregnancy"
        case cycle = "Cycle & Ovulation"
        case lifeStages = "Women’s Health"

        var id: String { rawValue }

        var systemImage: String {
            switch self {
            case .pregnancy: "figure.and.child.holdinghands"
            case .cycle: "circle.hexagongrid"
            case .lifeStages: "heart.text.square"
            }
        }
    }

    let id = UUID()
    let title: String
    let source: String
    let url: URL
    let systemImage: String
    let color: Color
    let category: Category

    static let resources: [HealthResource] = [
        HealthResource(
            title: "Pregnancy health",
            source: "Office on Women’s Health",
            url: URL(string: "https://womenshealth.gov/pregnancy")!,
            systemImage: "figure.and.child.holdinghands",
            color: .pink,
            category: .pregnancy
        ),
        HealthResource(
            title: "Planning for pregnancy",
            source: "Centers for Disease Control and Prevention",
            url: URL(string: "https://www.cdc.gov/pregnancy/about/index.html")!,
            systemImage: "checklist",
            color: .blue,
            category: .pregnancy
        ),
        HealthResource(
            title: "Your menstrual cycle",
            source: "Office on Women’s Health",
            url: URL(string: "https://womenshealth.gov/menstrual-cycle/your-menstrual-cycle")!,
            systemImage: "calendar",
            color: .red,
            category: .cycle
        ),
        HealthResource(
            title: "Ovulation calculator",
            source: "Office on Women’s Health",
            url: URL(string: "https://womenshealth.gov/ovulation-calculator")!,
            systemImage: "sparkles",
            color: .teal,
            category: .cycle
        ),
        HealthResource(
            title: "Polycystic ovary syndrome",
            source: "Office on Women’s Health",
            url: URL(string: "https://womenshealth.gov/a-z-topics/polycystic-ovary-syndrome")!,
            systemImage: "waveform.path.ecg",
            color: .indigo,
            category: .lifeStages
        ),
        HealthResource(
            title: "Menopause",
            source: "Office on Women’s Health",
            url: URL(string: "https://womenshealth.gov/menopause")!,
            systemImage: "thermometer.sun",
            color: .orange,
            category: .lifeStages
        )
    ]
}

private struct TipsBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.98, green: 0.95, blue: 0.97),
                Color(red: 0.94, green: 0.98, blue: 0.97),
                Color(.systemGroupedBackground)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}
