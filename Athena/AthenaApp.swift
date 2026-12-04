import SwiftUI

@main
struct AthenaApp: App {
    // Made here, not in a view, so it exists when iOS relaunches the app in
    // the background for the glasses.
    @State private var model = AthenaModel.live()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
    }
}
