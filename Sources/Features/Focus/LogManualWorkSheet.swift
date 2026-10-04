import SwiftUI

struct LogManualWorkSheet: View {
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var profile: UserProfileStore
    @EnvironmentObject private var xpStore: XPStore
    @Environment(\.dismiss) private var dismiss

    @State private var description = ""
    @State private var category: ActivityCategory = .programming

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("What did you do?")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        TextField("e.g. Solved the two-sum problem", text: $description)
                            .textFieldStyle(.plain)
                            .padding(10)
                            .background(AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Category")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        VStack(spacing: 6) {
                            ForEach(ActivityCategory.allCases) { option in
                                Button {
                                    category = option
                                } label: {
                                    HStack {
                                        Text(option.rawValue)
                                            .font(.system(size: 13))
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Spacer()
                                        if category == option {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(AppTheme.accentGreen)
                                        }
                                    }
                                    .padding(10)
                                    .background(category == option ? AppTheme.accentGreenDim : AppTheme.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button {
                        activityStore.logManualSolve(description, category: category)
                        xpStore.award(8, reason: "Logged manual work")
                        dismiss()
                    } label: {
                        Text("Log it")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.onAccentGreen)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(AppTheme.accentGreen)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(description.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(16)
            }
            .screenBackground()
            .onAppear {
                if let preferred = ActivityCategory.allCases.first(where: { profile.focusCategories.contains($0) }) {
                    category = preferred
                }
            }
            .navigationTitle("Log manual work")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    LogManualWorkSheet()
        .environmentObject(ActivityStore())
        .environmentObject(UserProfileStore())
        .environmentObject(XPStore())
}
