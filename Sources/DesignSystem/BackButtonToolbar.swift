import SwiftUI

// Every modal screen in the app used to dismiss via a "Done" (or "Close"/"Skip") button in the
// top-right — a confirmation-style affordance that reads wrong for a screen that's just "go
// back," not "confirm a change you made." Replaced app-wide with a plain back chevron, top-left,
// matching standard push-navigation chrome even though these are still .sheet() presentations
// under the hood (each with no real "back" to go to but this one). Cancel/Save-style compose
// screens (Cancel the "New Entry" draft, Cancel the assessment intro, etc.) are a different
// semantic — discarding an in-progress edit, not just closing a read screen — and keep their own
// explicit "Cancel" wording rather than switching to this.
extension View {
    func backButtonToolbar(_ dismiss: DismissAction) -> some View {
        // Hides the system-provided back button so there's never a duplicate — `dismiss()` pops
        // a pushed view (one shown via navigationDestination(isPresented:/item:)) exactly the
        // same way it closes a sheet, so every destination's existing dismiss-calling code works
        // unchanged whether it's presented modally or pushed. The slide transition and interactive
        // edge-swipe-back gesture come from NavigationStack's own push/pop mechanics, not from
        // which back button happens to be visible.
        navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            // A 17 pt glyph is too small to hit reliably; 44 pt is Apple's minimum.
                            // Centered, so it sits in the middle of the round button iOS draws around it.
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Back")
                }
            }
    }
}
