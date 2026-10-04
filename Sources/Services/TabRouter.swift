import Foundation

enum RootTab {
    case home, focus, think, profile
}

// Lets a deeply-nested flow (Profile -> Reasoning sheet -> Assessment Intro sheet -> pushed
// Session -> Results) collapse back to the Home tab in one shot. Each sheet-presenting view
// along the chain observes `dismissToken` and closes itself when it changes, so bumping the
// token once from the innermost view cascades all the way out.
@MainActor
final class TabRouter: ObservableObject {
    @Published var selectedTab: RootTab = .home
    @Published var dismissToken = UUID()

    func returnHome() {
        selectedTab = .home
        dismissToken = UUID()
    }
}
