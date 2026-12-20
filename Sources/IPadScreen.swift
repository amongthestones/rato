import SwiftUI

struct IPadScreen: View {
    @State private var helper = PairingHelper()
    @State private var pointerSeen = false
    @State private var clicks = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Open Rato on your iPhone and keep it next to this iPad.")
                    Button("Pair with iPhone") { helper.begin() }
                        .disabled(helper.step == .searching || helper.step == .pairing)
                    status
                } header: {
                    Text("Connect")
                } footer: {
                    Text("You only do this once. After that, just open Rato on your iPhone. You don't need to open it here again.")
                }
                Section {
                    LabeledContent("Pointer") { Text(pointerSeen ? "Working" : "Move a finger on your iPhone") }
                    Button { clicks += 1 } label: {
                        LabeledContent("Click here") { clicks == 0 ? Text("Not yet") : Text(clicks, format: .number) }
                    }
                } header: {
                    Text("Try it")
                }
                Section {
                    NavigationLink("Gestures") { GesturesView() }
                } footer: {
                    Text("Change the pointer speed in Settings > General > Trackpad. You'll see that page while your iPhone is connected.")
                }
            }
            .navigationTitle("Rato")
        }
        #if DEBUG
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-demoConnected") else { return }
            helper.demo()
            pointerSeen = true
            clicks = 1
        }
        #endif
        .onContinuousHover { phase in
            if case .active = phase { pointerSeen = true }
        }
    }

    @ViewBuilder private var status: some View {
        switch helper.step {
        case .idle: EmptyView()
        case .searching: progress("Looking for your iPhone")
        case .pairing: progress("If you're asked to pair, tap Pair on both devices")
        case .paired: Text("Connected. Move a finger on your iPhone to see the pointer.")
        case .failed(let reason): Text(reason).foregroundStyle(.red)
        }
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        HStack {
            Text(text).foregroundStyle(.secondary)
            Spacer()
            ProgressView()
        }
    }
}
