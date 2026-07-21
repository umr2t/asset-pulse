import SwiftUI

@main
struct AssetPulseApp: App {
    @StateObject private var store = FinanceStore()

    var body: some Scene {
        WindowGroup("资产脉搏") {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 980, minHeight: 680)
        }
        .defaultSize(width: 1180, height: 800)
        .windowResizability(.contentMinSize)
    }
}
