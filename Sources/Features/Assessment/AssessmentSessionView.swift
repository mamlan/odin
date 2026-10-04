import SwiftUI

struct AssessmentSessionView: View {
    let tier: AssessmentTier

    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var router: TabRouter
    @Environment(\.dismiss) private var dismiss

    @State private var items: [AssessmentItem] = []
    @State private var currentIndex = 0
    @State private var responses: [(item: AssessmentItem, wasCorrect: Bool)] = []
    @State private var selectedIndex: Int?
    @State private var finalResult: AssessmentResult?

    var body: some View {
        NavigationStack {
            Group {
                if let finalResult {
                    AssessmentResultsView(result: finalResult, onDone: { router.returnHome() })
                } else if !items.isEmpty {
                    questionView
                }
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if finalResult == nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
        }
        .onAppear {
            if items.isEmpty {
                items = assessmentStore.assembleBattery(tier: tier)
            }
        }
    }

    private var questionView: some View {
        let item = items[currentIndex]
        return VStack(spacing: 0) {
            scrollableContent(for: item)

            PrimaryButton(
                title: currentIndex == items.count - 1 ? "Finish" : "Next",
                isEnabled: selectedIndex != nil
            ) {
                advance(item: item)
            }
            .padding(16)
        }
    }

    private func scrollableContent(for item: AssessmentItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(item.domain.shortLabel)
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Text("\(currentIndex + 1) of \(items.count)")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textTertiary)
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(AppTheme.surface)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(AppTheme.accentGreen)
                            .frame(width: geometry.size.width * (Double(currentIndex) / Double(items.count)))
                    }
                }
                .frame(height: 5)

                if let passage = item.passage {
                    Text(passage)
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                        .cardStyle()
                }

                Text(item.prompt)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if item.isShapeBased {
                    HStack(spacing: 12) {
                        ForEach(Array(item.sequence.enumerated()), id: \.offset) { _, tile in
                            PatternTileView(tile: tile)
                        }
                        PatternTileView(tile: .blank)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)

                    VStack(spacing: 8) {
                        ForEach(Array(item.shapeChoices.enumerated()), id: \.offset) { index, tile in
                            choiceRow(index: index) {
                                PatternTileView(tile: tile, size: 32)
                            }
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        ForEach(Array(item.textChoices.enumerated()), id: \.offset) { index, text in
                            choiceRow(index: index) {
                                Text(text)
                                    .font(.appBody)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func choiceRow<Content: View>(index: Int, @ViewBuilder content: () -> Content) -> some View {
        Button {
            selectedIndex = index
        } label: {
            HStack {
                content()
                Spacer()
                if selectedIndex == index {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppTheme.accentGreen)
                }
            }
            .padding(12)
            .background(selectedIndex == index ? AppTheme.accentGreenDim : AppTheme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func advance(item: AssessmentItem) {
        guard let selectedIndex else { return }
        responses.append((item: item, wasCorrect: selectedIndex == item.correctIndex))
        self.selectedIndex = nil

        if currentIndex == items.count - 1 {
            assessmentStore.recordResult(tier: tier, responses: responses)
            xpStore.award(tier == .full ? 30 : 15, reason: "Completed a reasoning check")
            finalResult = assessmentStore.latestResult
        } else {
            currentIndex += 1
        }
    }
}

#Preview {
    AssessmentSessionView(tier: .quick)
        .environmentObject(AssessmentStore())
        .environmentObject(XPStore())
        .environmentObject(TabRouter())
}
