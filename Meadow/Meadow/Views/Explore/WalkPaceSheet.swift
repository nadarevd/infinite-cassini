import SwiftUI

/// Development only: speed and fix rate of the simulated walk, opened from
/// the map's tools menu while a walk runs. A sheet because a menu cannot hold
/// a slider; short, and the map stays live behind it, so a change is seen as
/// it applies.
struct WalkPaceSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var pace: WalkPace { model.location.walkPace }

    private var speedPosition: Binding<Double> {
        Binding { WalkPace.position(forSpeed: pace.speed) } set: {
            model.location.walkPace.speed = WalkPace.speed(atPosition: $0)
        }
    }

    private var interval: Binding<Double> {
        Binding { pace.interval } set: { model.location.walkPace.interval = $0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Speed", value: Self.speedText(pace))
                    Slider(value: speedPosition, in: 0...1)
                        .accessibilityLabel("Speed")
                        .accessibilityValue(Self.speedText(pace))
                    FlowLayout(spacing: Meadow.Space.s, lineSpacing: Meadow.Space.s) {
                        ForEach(WalkPace.Preset.allCases) { preset in
                            Button(preset.title) { model.location.walkPace.speed = preset.speed }
                                .buttonStyle(.bordered)
                                .tint(pace.preset == preset ? Color.accentColor : .secondary)
                        }
                    }
                } footer: {
                    if pace.isRefusedByServer {
                        Text("Over 100 m/s the server refuses fixes once you have moved 500 m (MW430, "
                             + "\"Your location jumped\"): nearby seeds and collecting stop until you slow down.")
                            .foregroundStyle(Meadow.statusError)
                    }
                }

                Section {
                    LabeledContent("Fix every",
                                   value: "\(pace.interval.formatted(.number.precision(.fractionLength(1)))) s")
                    Slider(value: interval, in: WalkPace.intervalRange, step: 0.5)
                        .accessibilityLabel("Fix every")
                } footer: {
                    Text("\(Int(pace.stepMeters.rounded())) m between fixes. Changes apply to the next fix.")
                }
            }
            .navigationTitle("Simulated walk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    static func speedText(_ pace: WalkPace) -> String {
        let name = pace.preset.map { "\($0.title) · " } ?? ""
        let speed = pace.speed.formatted(.number.precision(.significantDigits(2...3)))
        return "\(name)\(speed) m/s · \(Int(pace.kilometresPerHour.rounded())) km/h"
    }
}
