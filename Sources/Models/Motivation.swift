import Foundation

// Answers to onboarding's "What would you like to improve?" — multi-select, never framed as good
// or bad. Order here is the order shown, and `primaryMotivation` takes the first selected one.
enum Motivation: String, CaseIterable, Codable, Identifiable {
    case thinkMore = "Think for myself more"
    case useLess = "Use AI less"
    case focus = "Focus better"
    case learn = "Learn more independently"
    case reflect = "Reflect more"
    case phone = "Spend less time on my phone"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .thinkMore: return "brain.head.profile"
        case .useLess: return "minus.circle"
        case .focus: return "scope"
        case .learn: return "graduationcap"
        case .reflect: return "text.bubble"
        case .phone: return "iphone"
        }
    }

    /// Short line shown under the app name on Home.
    var homeTagline: String {
        switch self {
        case .thinkMore: return "Goal: think for myself more"
        case .useLess: return "Goal: use AI less"
        case .focus: return "Goal: focus better"
        case .learn: return "Goal: learn independently"
        case .reflect: return "Goal: reflect more"
        case .phone: return "Goal: less time on my phone"
        }
    }
}
