import SwiftUI

/// Switches among ampacity, conduit fill, and the amp lookup.
/// The ampacity screen itself is unchanged.
struct RootView: View {
    private enum Screen: String, CaseIterable, Identifiable {
        case ampacity = "Ampacity"
        case conduitFill = "Conduit Fill"
        case ampLookup = "Amp Lookup"
        var id: String { rawValue }
    }

    @State private var screen: Screen = {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--show-amp-lookup") || arguments.contains("--show-amp-lookup-watts") {
            return .ampLookup
        }
        if arguments.contains("--show-conduit-fill") { return .conduitFill }
        return .ampacity
    }()

    var body: some View {
        VStack(spacing: 0) {
            Picker("Screen", selection: $screen) {
                ForEach(Screen.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 4)
            .accessibilityLabel("Switch screens")

            switch screen {
            case .ampacity:
                ContentView()
            case .conduitFill:
                ConduitFillView()
            case .ampLookup:
                NavigationStack {
                    AmpLookupView()
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
