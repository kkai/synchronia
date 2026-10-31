//
//  ContentView.swift
//  Synchrona
//
//  Created by kai on 30.07.25.
//

import SwiftUI

struct ContentView: View {
    /// Injected by `SynchronaApp` rather than created here. See the note on
    /// `SynchronaApp.store` for why that matters on macOS.
    @Environment(TimeZoneStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 0) {
            // The Mac window already has a title bar saying "Synchrona"; a
            // wordmark one row below it made the window say its own name twice.
            // On iOS there is no title bar, so the wordmark is the only thing
            // naming the app and stays.
            #if !os(macOS)
            header
            #endif

            cityList

            #if !os(macOS)
            SelectionBar()
            #endif

            TimeSlider(timeOffset: $store.timeOffset,
                       accessibilityValue: store.selectionDescription(clockStyle: clockStyle))
                // The strip is a fixed 80pt band; its numerals may grow a
                // little, but the value is spoken, and the cards carry the
                // large text.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .background(Theme.abyss)
        .sheet(isPresented: $store.isPresentingCitySearch) {
            CitySearchView(store: store)
        }
        #if !os(macOS)
        .sheet(isPresented: $store.isPresentingSettings) {
            SettingsView()
                .tint(Theme.meridian)
        }
        #endif
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 320)
        // Plain ⌘C copies the times whenever no text field has the focus;
        // Edit ▸ Copy Times (⇧⌘C) works from anywhere.
        .onCopyCommand {
            [NSItemProvider(object: store.snapshotText(clockStyle: clockStyle) as NSString)]
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: store.snapshotText(clockStyle: clockStyle)) {
                    Label("Share Times", systemImage: "square.and.arrow.up")
                }
                .help("Share the selected time in every city")
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.isPresentingCitySearch = true
                } label: {
                    Label("Add City", systemImage: "plus")
                }
                .help("Add a city")
            }
        }
        #endif
        // One tick per minute, on the minute, so the cards change when every
        // other clock on the device does. The 1.1 timer fired 60 s after
        // launch, whenever that was, and was rebuilt with every render.
        .task {
            while !Task.isCancelled {
                store.tick()
                let next = Calendar.current.nextDate(after: Date(),
                                                     matching: DateComponents(second: 0),
                                                     matchingPolicy: .nextTime) ?? Date().addingTimeInterval(60)
                try? await Task.sleep(for: .seconds(max(next.timeIntervalSinceNow, 0) + 0.05))
            }
        }
        // A suspended app's sleep does not wake on time; catch up on return.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.tick() }
        }
    }

    /// The rows.
    ///
    /// iOS uses a List, for swipe to delete and hold-and-drag to reorder, with
    /// insets, separators and row backgrounds stripped so the cards look as
    /// they did in 1.0: full-bleed blocks with a 1pt seam of `abyss` between.
    /// The Mac keeps 1.0's ScrollView, because a macOS List insets its rows
    /// whatever `listRowInsets` says, and the design is edge to edge; there,
    /// removal is Edit ▸ Remove City (⌘⌫).
    @ViewBuilder
    private var cityList: some View {
        #if os(macOS)
        ScrollView {
            LazyVStack(spacing: 1) {
                ForEach(store.cities) { city in
                    row(for: city)
                        .onTapGesture { store.selectedCityID = city.id }
                        // The 3pt bar is the only visible sign of selection;
                        // VoiceOver needs to hear which row Remove City and
                        // Move Up/Down will act on.
                        .accessibilityAddTraits(store.selectedCityID == city.id
                                                ? [.isButton, .isSelected] : .isButton)
                        // Drag a row onto another to take its place; Edit ▸
                        // Move Up/Down (⌥⌘↑/↓) does the same from the keyboard.
                        .draggable(city.id)
                        .dropDestination(for: String.self) { ids, _ in
                            guard let id = ids.first else { return false }
                            withAnimation(.easeOut(duration: 0.2)) {
                                store.moveCity(withID: id, onto: city.id)
                            }
                            return true
                        }
                        .overlay(alignment: .leading) {
                            if store.selectedCityID == city.id {
                                Rectangle()
                                    .fill(city.isLocal ? Theme.onMeridian : Theme.meridian)
                                    .frame(width: 3)
                            }
                        }
                }
            }
        }
        #else
        List {
            ForEach(store.cities) { city in
                row(for: city)
                    .padding(.bottom, 1)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Theme.abyss)
                    // The local city is the reference every other row is read
                    // against; it can move, but not go.
                    .deleteDisabled(city.isLocal)
            }
            .onMove { store.moveCities(from: $0, to: $1) }
            .onDelete { store.removeCities(at: $0) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        #endif
    }

    private func row(for city: CityTimeZone) -> some View {
        TimeZoneCard(
            city: city,
            time: store.projectedTime,
            referenceTime: store.now
        )
        .contentShape(Rectangle())
        .contextMenu {
            #if os(macOS)
            Button("Move Up") {
                store.selectedCityID = city.id
                store.moveSelectedCity(by: -1)
            }
            .disabled(store.cities.first?.id == city.id)
            Button("Move Down") {
                store.selectedCityID = city.id
                store.moveSelectedCity(by: 1)
            }
            .disabled(store.cities.last?.id == city.id)
            if !city.isLocal { Divider() }
            #endif
            if !city.isLocal {
                Button("Remove", role: .destructive) {
                    store.removeCity(city)
                }
            }
        }
    }

    #if !os(macOS)
    private var header: some View {
        HStack {
            Text("synchrona")
                .font(Theme.light(30, relativeTo: .title))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityAddTraits(.isHeader)
                .tracking(3)
                .foregroundColor(Theme.paper)

            Spacer()

            ShareLink(item: store.snapshotText(clockStyle: clockStyle),
                      preview: SharePreview("Times in your cities")) {
                Image(systemName: "square.and.arrow.up")
                    .font(.title2.weight(.light))
                    .foregroundColor(Theme.paper)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Share Times")
            .accessibilityHint("Shares the selected time in every city as text")
            .accessibilityIdentifier("shareTimes")

            Button(action: { store.isPresentingSettings = true }) {
                Image(systemName: "gearshape")
                    .font(.title2.weight(.light))
                    .foregroundColor(Theme.paper)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Settings")

            Button(action: { store.isPresentingCitySearch = true }) {
                Image(systemName: "plus")
                    .font(.title2.weight(.light))
                    .foregroundColor(Theme.paper)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Add City")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 15)
        .background(Theme.abyss)
        .frame(maxWidth: .infinity)
    }
    #endif
}

#if !os(macOS)
/// The line above the strip: what the cards show, and the way back to now.
///
/// iOS had only a 10pt triangle over the strip, so nothing said which time was
/// picked, or that the cards had stopped following the clock at all. The bar is
/// always there, so the list above does not jump when the Now button appears.
private struct SelectionBar: View {
    @Environment(TimeZoneStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system

    var body: some View {
        HStack(spacing: 12) {
            Text(readout)
                .font(Theme.mono(13, relativeTo: .footnote))
                .foregroundColor(Theme.mist)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("selectionReadout")

            Spacer(minLength: 0)

            if !store.isFollowingNow {
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        store.jumpToNow()
                    }
                } label: {
                    Text("Now")
                        .font(Theme.medium(15, relativeTo: .subheadline))
                        .foregroundColor(Theme.onMeridian)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Theme.meridian, in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to now")
                .accessibilityHint("Shows the current time in every city again")
                .accessibilityIdentifier("nowButton")
                .transition(.opacity)
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 20)
        .frame(maxWidth: 820)
        .frame(maxWidth: .infinity)
        .background(Theme.abyss)
        .sensoryFeedback(.selection, trigger: store.isFollowingNow) { _, following in following }
    }

    /// "Now · 14:37 your time", or "Pinned · 16:00 your time"; a pin on
    /// another day than today names the weekday ("Pinned · Sat 00:00").
    private var readout: String {
        let time = store.projectedTime
        guard let local = store.cities.first(where: \.isLocal) else { return "" }
        var format = clockStyle.timeFormat()
        if clockStyle.showsMeridiem() { format += " a" }
        if local.dayOffset(from: store.now, for: time) != 0 { format = "EEE " + format }
        let stamp = local.timeString(for: time, format: format)
        return store.isFollowingNow ? "Now · \(stamp) your time" : "Pinned · \(stamp) your time"
    }
}
#endif

#Preview {
    ContentView()
        .environment(TimeZoneStore())
}
