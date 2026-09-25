import SwiftUI

/// Weekly quest board — resets every Monday.
struct QuestsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    resetCountdown

                    ForEach(model.quests) { quest in
                        questCard(quest)
                    }
                }
                .padding(16)
            }
            .navigationTitle("Quests")
            .refreshable {
                await model.loadGarden()
                model.refreshQuests()
            }
            .task {
                model.refreshQuests()
            }
        }
    }

    private var resetCountdown: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.clockwise.circle")
                .foregroundStyle(Color.accentColor)
            Text("New quests \(QuestFactory.nextResetDate.formatted(.relative(presentation: .named)))")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer()
            let done = model.quests.filter(\.isComplete).count
            Text("\(done)/\(model.quests.count) complete")
                .font(.footnote.weight(.semibold).monospacedDigit())
        }
        .padding(.horizontal, 4)
    }

    private func questCard(_ quest: Quest) -> some View {
        HStack(spacing: 14) {
            Image(systemName: quest.symbolName)
                .font(.title3)
                .frame(width: 46, height: 46)
                .foregroundStyle(quest.isComplete ? .white : Color.accentColor)
                .background(
                    quest.isComplete ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.accentColor.opacity(0.12)),
                    in: Circle())

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(quest.title)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if quest.isComplete {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(Color.accentColor)
                    } else {
                        Text(progressLabel(quest))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Text(quest.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ProgressView(value: quest.fraction)
                    .tint(quest.isComplete ? Color.accentColor : Color.accentColor.opacity(0.7))

                if QuestFactory.rewardsAreGranted {
                    Label(quest.reward, systemImage: "gift.fill")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func progressLabel(_ quest: Quest) -> String {
        if quest.id == "walk-2000" {
            return String(format: "%.1f/%.0f km", Double(quest.progress) / 1000, Double(quest.target) / 1000)
        }
        return "\(min(quest.progress, quest.target))/\(quest.target)"
    }
}
