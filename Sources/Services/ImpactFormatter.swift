import Foundation

// Water and time figures are estimates (see UsageStore.Settings.litersPerMessage), so they're
// always shown with an approximate marker and in units that don't imply false precision.
enum ImpactFormatter {
    static func water(liters: Double) -> String {
        guard liters > 0 else { return "0 mL" }
        if liters >= 1 { return String(format: "\u{2248}%.1f L", liters) }
        let milliliters = Int((liters * 1000).rounded())
        return milliliters < 1 ? "<1 mL" : "\u{2248}\(milliliters) mL"
    }

    static let waterFootnote = "Water is an estimate (about 5 mL per message you avoid). Published figures range from under 1 mL to tens of mL per message depending on how the data center is counted \u{2014} it can\u{2019}t be measured on your phone."
}
