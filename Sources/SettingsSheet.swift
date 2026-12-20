import SwiftUI

struct SettingsSheet: View {
    let link: TrackpadLink
    @AppStorage("holdToDrag") private var holdToDrag = true
    @AppStorage("showsButtons") private var showsButtons = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if link.status == .connected { connected } else { nearby }
                Section("Trackpad") {
                    NavigationLink { GesturesView() } label: { Label("Gestures", systemImage: "hand.draw") }
                    Toggle(isOn: $showsButtons) {
                        Text("Click buttons")
                        Text("Left and right, along the bottom")
                    }
                    Toggle(isOn: $holdToDrag) {
                        Text("Hold to drag")
                        Text("Rest a finger, then move it")
                    }
                }
                Section {
                    LabeledContent("Pointer speed") { Text("On your iPad") }
                } footer: {
                    Text("On your iPad, open Settings > General > Trackpad. You can change the scrolling direction there too.")
                }
                if link.hostName != nil {
                    Section {
                        Button("Forget This iPad", role: .destructive) { link.forget(); dismiss() }
                    } footer: {
                        Text("On your iPad, go to Settings > Bluetooth and forget this iPhone too.")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .onAppear { if link.status != .connected { link.scan() } }
        .onDisappear { link.stopScan() }
    }

    private var connected: some View {
        Section {
            LabeledContent { Text("Connected") } label: { Label(link.hostName ?? "iPad", systemImage: "ipad.landscape") }
            Button("Disconnect") { link.disconnect(); dismiss() }
        } footer: {
            Text("Your iPad hides its keyboard while Rato is connected. To bring it back, tap the keyboard button above the trackpad.")
        }
    }

    private var nearby: some View {
        Section {
            let iPads = link.nearby.filter(\.looksLikeIPad)
            ForEach(iPads) { device in
                Button { link.connect(to: device); dismiss() } label: {
                    Label(device.name, systemImage: "ipad.landscape")
                }
            }
            if iPads.isEmpty {
                LabeledContent { ProgressView() } label: {
                    Text("Looking for your iPad").foregroundStyle(.secondary)
                }
            }
            NavigationLink("Can't find your iPad?") {
                ConnectionHelp(link: link) { dismiss() }
            }
        } header: {
            Text("Your iPad")
        }
    }
}

private struct ConnectionHelp: View {
    let link: TrackpadLink
    let done: () -> Void

    var body: some View {
        Form {
            Section("Try this") {
                Label("Unlock your iPad and keep it close.", systemImage: "lock.open")
                Label("Check that Bluetooth is on.", systemImage: "switch.2")
                Label("Install Rato on your iPad too, open it and tap Pair with iPhone.", systemImage: "ipad.and.iphone")
            }
            Section {
                ForEach(link.nearby.filter { !$0.looksLikeIPad }) { device in
                    Button(device.name) { link.connect(to: device); done() }
                }
            } header: {
                Text("Other devices nearby")
            } footer: {
                Text("If you gave your iPad its own name, it may be in this list.")
            }
        }
        .navigationTitle("Can't find your iPad?")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GesturesView: View {
    private struct Gesture: Identifiable {
        let title: LocalizedStringKey, how: LocalizedStringKey, symbol: String
        var id: String { symbol }
    }

    private let gestures = [
        Gesture(title: "Click", how: "Tap with one finger.", symbol: "cursorarrow.click"),
        Gesture(title: "Right click", how: "Tap with two fingers.", symbol: "cursorarrow.click.2"),
        Gesture(title: "Drag", how: "Rest a finger until you feel a click, then move it.", symbol: "cursorarrow.and.square.on.square.dashed"),
        Gesture(title: "Scroll", how: "Slide two fingers.", symbol: "arrow.up.and.down"),
        Gesture(title: "Zoom", how: "Pinch with two fingers.", symbol: "plus.magnifyingglass"),
        Gesture(title: "Go Home", how: "Swipe up with three fingers.", symbol: "house"),
        Gesture(title: "See open apps", how: "Swipe up with three fingers and hold.", symbol: "square.on.square"),
        Gesture(title: "Switch apps", how: "Swipe left or right with three fingers.", symbol: "arrow.left.and.right"),
    ]

    var body: some View {
        List(gestures) { gesture in
            Label {
                Text(gesture.title)
                Text(gesture.how).font(.subheadline).foregroundStyle(.secondary)
            } icon: {
                Image(systemName: gesture.symbol)
            }
        }
        .navigationTitle("Gestures")
        .navigationBarTitleDisplayMode(.inline)
    }
}
