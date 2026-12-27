import SwiftUI

struct IPhoneScreen: View {
    @State private var link = TrackpadLink()
    @State private var showsMedia = false
    @State private var showsSettings = false
    @AppStorage("holdToDrag") private var holdToDrag = true
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { space in
                mouse
                    .frame(width: min(space.size.width, space.size.height * MouseShape.widest))
                    .frame(maxWidth: .infinity)
            }
            if isConnected, showsMedia { mediaBar }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
        .background(Color(Palette.page))
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .sheet(isPresented: $showsSettings) {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoGestures") {
                NavigationStack { GesturesView() }
            } else {
                SettingsSheet(link: link)
            }
            #else
            SettingsSheet(link: link)
            #endif
        }
        .onAppear {
            link.start()
            #if DEBUG
            showsSettings = ProcessInfo.processInfo.arguments.contains("-demoSettings")
            showsMedia = ProcessInfo.processInfo.arguments.contains("-demoMedia")
            #endif
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { link.enterForeground() }
            if phase == .background { link.enterBackground() }
        }
        .onChange(of: link.status, initial: true) { _, status in
            UIApplication.shared.isIdleTimerDisabled = status == .connected
        }
    }

    private var isConnected: Bool { link.status == .connected }

    /// The outline leaves the corners free, so that's where the small buttons go.
    @ViewBuilder private var mouse: some View {
        if !isConnected, typeSize.isAccessibilitySize {
            // Text this large doesn't fit in the palm
            ScrollView { notConnected.padding(.top, 60) }
                .overlay(alignment: .topTrailing) { settingsButton }
        } else {
            MouseSurface(link: link, isLive: isConnected, holdToDrag: holdToDrag)
                .overlay { if !isConnected { palmMessage } }
                .overlay(alignment: .topTrailing) { settingsButton }
                .overlay(alignment: .bottomLeading) {
                    if isConnected {
                        barButton("Show or hide the iPad's keyboard", "keyboard", isOn: false) { link.press(.screenKeyboard) }
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if isConnected { barButton("Media controls", "playpause", isOn: showsMedia) { showsMedia.toggle() } }
                }
        }
    }

    private var palmMessage: some View {
        GeometryReader { space in
            let top = MouseShape(frame: CGRect(origin: .zero, size: space.size)).seamY(at: space.size.width / 2)
            notConnected
                .padding(.horizontal, 20)
                .frame(width: space.size.width, height: (space.size.height - top) * 0.88)
                .offset(y: top)
        }
    }

    private var settingsButton: some View {
        barButton("Settings", "gearshape", isOn: false) { showsSettings = true }
    }

    private func barButton(_ label: LocalizedStringKey, _ symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .foregroundStyle(Color(isOn ? Palette.ink : Palette.quiet))
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var mediaBar: some View {
        HStack(spacing: 0) {
            mediaButton("Previous track", "backward.fill", .previous)
            mediaButton("Play or pause", "playpause.fill", .playPause)
            mediaButton("Next track", "forward.fill", .next)
            mediaButton("Mute", "speaker.slash.fill", .mute)
            mediaButton("Volume down", "speaker.minus.fill", .volumeDown)
            mediaButton("Volume up", "speaker.plus.fill", .volumeUp)
        }
        .background(Color(Palette.surface), in: .rect(cornerRadius: 16))
    }

    private func mediaButton(_ label: LocalizedStringKey, _ symbol: String, _ key: MediaKey) -> some View {
        Button { link.press(key) } label: {
            Image(systemName: symbol)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(.rect)
        }
        .buttonRepeatBehavior(key == .volumeUp || key == .volumeDown ? .enabled : .disabled)
        .foregroundStyle(.primary)
        .accessibilityLabel(label)
    }

    @ViewBuilder private var notConnected: some View {
        switch link.status {
        case .starting:
            ProgressView().frame(maxHeight: .infinity)
        case .connecting(let name):
            message("Connecting to \(name)", "ipad.landscape",
                    "If your iPad asks to pair, tap Pair.") {
                Button("Cancel") { link.disconnect() }
            }
        case .waiting:
            if let name = link.hostName {
                message("Looking for \(name)", "ipad.landscape", "Keep your iPad nearby and unlocked.") {
                    Button("Choose another iPad") { showsSettings = true }
                }
            } else {
                message("Connect your iPad", "ipad.landscape", "Keep it nearby and unlocked.") {
                    Button("Choose your iPad") { showsSettings = true }
                }
            }
        case .stopped:
            message("Disconnected", "ipad.landscape", "Your iPad can use its own keyboard again.") {
                Button("Connect again") { link.reconnect() }
            }
        case .bluetoothOff:
            message("Bluetooth is off", "antenna.radiowaves.left.and.right.slash",
                    "Turn it on in Control Center.") {}
        case .notAllowed:
            message("Rato can't use Bluetooth", "hand.raised", "Allow Bluetooth for Rato in Settings.") {
                Button("Open Settings") {
                    UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
                }
            }
        case .unsupported:
            message("No Bluetooth here", "antenna.radiowaves.left.and.right.slash",
                    "Rato needs a real iPhone. It can't connect from the Simulator.") {}
        case .failed(let reason):
            message("Rato couldn't start", "exclamationmark.triangle", "\(reason)") {
                Button("Try again") { link.reconnect() }
            }
        case .connected:
            EmptyView()
        }
    }

    private func message(_ title: LocalizedStringKey, _ symbol: String, _ text: LocalizedStringKey,
                         @ViewBuilder actions: () -> some View) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(text)
        } actions: {
            actions().buttonStyle(.bordered).controlSize(.large).tint(Color(Palette.ink))
        }
    }
}
