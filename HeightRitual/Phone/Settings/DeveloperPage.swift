import SwiftUI

/// For the team, not for families: opened by tapping the version in Settings five times.
/// Starts the exhibition's life story (`Exhibit`) on the phone and the wall.
struct DeveloperPage: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var settings = state.settings
        Form {
            Section {
                Button {
                    state.startExhibit()
                } label: {
                    Label("Play Nora's life story", systemImage: "play.fill")
                }
                Toggle("Auto play", isOn: $settings.exhibitAutoPlay)
                Toggle("Show background", isOn: $settings.exhibitBackground)
            } header: {
                Text("Exhibition")
            } footer: {
                Text("\(Exhibit.records.count) records from age 1 to 19, until Back. The knob, Left and Right (or a swipe) move by hand. With Auto play on they play on repeat; Confirm (or a tap on the clip) holds a record, and after \(Int(AppState.exhibitHoldSeconds)) seconds it plays on by itself. With Auto play off they only change by hand. The family on this phone is not changed.")
            }
        }
    }
}
