import SwiftUI

/// Switches between the ampacity reference and the conduit fill calculator.
/// The ampacity screen itself is unchanged.
struct RootView: View {
    private enum Screen: String, CaseIterable, Identifiable {
        case ampacity = "Ampacity"
        case conduitFill = "Conduit Fill"
        var id: String { rawValue }
    }

    @State private var screen: Screen = ProcessInfo.processInfo.arguments.contains("--show-conduit-fill")
        ? .conduitFill
        : .ampacity

    var body: some View {
        VStack(spacing: 0) {
            Picker("Screen", selection: $screen) {
                ForEach(Screen.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 4)
            .accessibilityLabel("Switch screens")

            switch screen {
            case .ampacity:
                ContentView()
            case .conduitFill:
                ConduitFillView()
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
