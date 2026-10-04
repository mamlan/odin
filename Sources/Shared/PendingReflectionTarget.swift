import FamilyControls
import ManagedSettings

// Which specific shielded target (app, website, or category) triggered a "think it through"
// prompt — persisted across the process boundary (ShieldActionExtension -> main app) purely so
// the guided flow can show the real app icon/name via SwiftUI's Label(ApplicationToken) init
// (see FamilyControls' Label extension) without Rethink's own code ever decoding what the token
// actually represents. Apple keeps tokens opaque by design; this only ever round-trips one.
enum PendingReflectionTarget: Codable {
    case application(ApplicationToken)
    case webDomain(WebDomainToken)
    case category(ActivityCategoryToken)
}
