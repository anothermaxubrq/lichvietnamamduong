import SwiftUI

@main
struct LichVietApp: App {
    var body: some Scene {
        WindowGroup { BlocScreen().task { SkinStore.shared.start() } }
    }
}
