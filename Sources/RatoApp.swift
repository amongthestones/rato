import SwiftUI

@main
struct RatoApp: App {
    var body: some Scene {
        WindowGroup {
            if UIDevice.current.userInterfaceIdiom == .pad { IPadScreen() } else { IPhoneScreen() }
        }
    }
}
