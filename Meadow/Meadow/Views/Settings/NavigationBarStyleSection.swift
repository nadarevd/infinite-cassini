import SwiftUI

/// Settings › Appearance › Navigation bar: where the plant button sits.
struct NavigationBarStyleSection: View {
    @Environment(AppModel.self) private var model

    private var style: Binding<NavigationBarStyle> {
        Binding {
            model.settings.navigationBarStyle
        } set: { newValue in
            guard newValue != model.settings.navigationBarStyle else { return }
            withAnimation(.smooth(duration: 0.35)) {
                model.settings.navigationBarStyle = newValue
            }
        }
    }

    var body: some View {
        Section {
            Picker("Navigation bar", selection: style) {
                ForEach(NavigationBarStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            .pickerStyle(.inline)
        } header: {
            Text("Appearance")
        } footer: {
            Text("Choose whether the plant button floats beside the tab bar or sits in the middle of it.")
        }
    }
}
