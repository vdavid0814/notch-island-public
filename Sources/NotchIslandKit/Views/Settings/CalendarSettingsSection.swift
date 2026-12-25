import SwiftUI

/// Live Activities ▸ Calendar: the notice before an event starts, with Join for a call (`MeetingWatch`).
struct CalendarSettingsSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.settingsPageVisit) private var visit
    @State private var holdsLease = false

    var body: some View {
        @Bindable var preferences = model.preferences
        let isOn = preferences.meetings.isOn, access = model.calendar.access
        Section("Calendar") {
            Toggle(isOn: Binding {
                isOn
            } set: { on in
                preferences.meetings.isOn = on
                // Turned on, it asks for what it needs; never by itself.
                if on, model.calendar.access == .notDetermined { model.calendar.requestAccess() }
            }) {
                InfoLabel("Show events about to start", "Shortly before an event in your calendar, the notch shows its title and how long is left. Held in a call — Zoom, Google Meet, Microsoft Teams, Webex, FaceTime and others — it has a Join button, and comes again as the call starts. All-day events and ones you declined are left out. Your events are read on this Mac only.")
            }
            if isOn, access != .granted {
                LabeledContent {
                    Button(access == .notDetermined ? "Allow…" : "Open System Settings") { model.calendar.requestAccess() }
                } label: {
                    StatusLabel(title: String(localized: "Calendar access needed"), tone: .attention)
                }
            }
            SettingPictureRow { ActivityPicture(activity: .meeting) { MeetingPicture() } }
            Picker(selection: $preferences.meetings.lead) {
                ForEach(MeetingSettings.leads, id: \.self) { Text("\($0) min").tag($0) }
            } label: {
                InfoLabel("Before the start", "How early the notice comes. An event added later than that shows at once.")
            }
            .choiceBar()
            .settingsFolded(!isOn)
            NoticeDuration(title: "Shown for", value: $preferences.meetings.duration, range: MeetingSettings.durations, step: 1)
                .settingsFolded(!isOn)
            Toggle(isOn: $preferences.meetings.showsCountdown) {
                InfoLabel("Keep the time left beside the notch", "For a call: after the notice, the minutes left stay beside the notch until you join, close it, or the call is five minutes old. Point at them for Join; click there to open the island.")
            }
            .settingsFolded(!isOn)
            Toggle(isOn: $preferences.meetings.callsOnly) {
                InfoLabel("Only events held in a call", "Leaves out events without a link to join: lunches, appointments, reminders to yourself.")
            }
            .settingsFolded(!isOn)
            // The widget goes by them too, so they stay with the notice off.
            if access == .granted, !model.calendar.calendars.isEmpty {
                LabeledContent {
                    CalendarsMenu(calendars: model.calendar.calendars, hidden: $preferences.meetings.hiddenCalendars)
                } label: {
                    InfoLabel("Calendars", "Which calendars the notch and the Up Next widget go by. One you add later is on.")
                }
            }
        }
        // The calendars' names, also while the notice is off; only while the page is looked at.
        .onChange(of: visit?.isShown ?? true, initial: true) { _, shown in hold(shown) }
        .onDisappear { hold(false) }
    }

    private func hold(_ holds: Bool) {
        if holds { model.calendar.refreshAccess() }
        guard holds != holdsLease else { return }
        holdsLease = holds
        if holds { model.calendar.acquire() } else { model.calendar.release() }
    }
}

/// The calendars, each switched on or off in a menu that says how many are on.
private struct CalendarsMenu: View {
    let calendars: [CalendarInfo]
    @Binding var hidden: Set<String>

    var body: some View {
        let on = calendars.filter { !hidden.contains($0.id) }
        Menu {
            ForEach(calendars) { calendar in
                Toggle(calendar.title, isOn: Binding {
                    !hidden.contains(calendar.id)
                } set: { shown in
                    if shown { hidden.remove(calendar.id) } else { hidden.insert(calendar.id) }
                })
            }
        } label: {
            Text(on.count == calendars.count ? String(localized: "All") : on.count == 1 ? on[0].title : String(localized: "\(on.count) of \(calendars.count)"))
        }
        .fixedSize()
    }
}

/// The notice in miniature, where there is no photograph of it (tests, a bare `swift run`).
struct MeetingPicture: View {
    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        MiniDesktop(width: 150, height: 56) {
            MiniIsland(width: 104, height: MiniMetrics.menuBar + 18) {
                HStack(spacing: 5 * k) {
                    Capsule().fill(.blue).frame(width: 1.5 * k, height: 10 * k)
                    Text("Design Review").font(.system(size: 6 * k, weight: .semibold))
                    Spacer(minLength: 2 * k)
                    Text("Join")
                        .font(.system(size: 6 * k, weight: .semibold))
                        .padding(.horizontal, 5 * k)
                        .padding(.vertical, 2 * k)
                        .background(MeetingStyle.join, in: .capsule)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8 * k)
                .padding(.top, (MiniMetrics.menuBar + 3) * k)
            }
        }
    }
}
