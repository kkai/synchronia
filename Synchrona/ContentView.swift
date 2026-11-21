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
    #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Layout readings only: the store keeps everything that must survive
    /// iPhone Duo opening, closing or turning (cities, the scrubbed time).
    @State private var windowSize: CGSize = .zero
    @State private var fold: DisplayFold?
    @State private var barsAreVertical = false
    #endif

    private var layout: LedgerLayout {
        #if os(macOS)
        .ledger
        #else
        LedgerLayout.resolve(isRegularWidth: horizontalSizeClass == .regular, size: windowSize)
        #endif
    }

    var body: some View {
        #if os(macOS)
        main
        #else
        // The stack exists for its toolbar: where the system draws vertical
        // bars (iPhone Duo's outer display, its inner display in landscape),
        // Share, Settings and Add move into that strip; elsewhere the bar is
        // hidden and the header keeps them, as in 1.3.
        NavigationStack {
            main
                .toolbar {
                    if barsAreVertical {
                        ToolbarItemGroup(placement: .primaryAction) {
                            shareButton
                            settingsButton
                            addButton
                        }
                    }
                }
                .toolbar(barsAreVertical ? .automatic : .hidden, for: .navigationBar)
                .background { VerticalBarsProbe(isVertical: $barsAreVertical) }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { windowSize = $0 }
        .onDisplayFoldChange { fold = $0 }
        #endif
    }

    private var main: some View {
        @Bindable var store = store
        return VStack(spacing: 0) {
            // The Mac window already has a title bar saying "Synchrona"; a
            // wordmark one row below it made the window say its own name twice.
            // On iOS there is no title bar, so the wordmark is the only thing
            // naming the app and stays.
            #if !os(macOS)
            header
            #endif

            #if os(macOS)
            cityList
            #else
            if layout == .planner {
                PlannerView(fold: fold)
            } else {
                cityList
            }

            SelectionBar(isPlanner: layout == .planner)
            #endif

            // In the planner the grid is the scrubber.
            if layout != .planner {
                TimeSlider(timeOffset: $store.timeOffset,
                           accessibilityValue: store.selectionDescription(clockStyle: clockStyle))
                    // The strip is a fixed 80pt band; its numerals may grow a
                    // little, but the value is spoken, and the cards carry the
                    // large text.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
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
        // The store ticks on the minute (`startClock`). A suspended app's
        // sleep does not wake on time, though; catch up on return.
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
            referenceTime: store.now,
            showsDayBand: layout == .bands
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
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .tracking(3)
                .foregroundColor(Theme.paper)

            Spacer()

            if !barsAreVertical {
                shareButton
                settingsButton
                addButton
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 15)
        // A wordmark and three 44pt buttons share one line; past xxLarge the
        // wordmark broke mid-word and the buttons overprinted each other. The
        // cards below carry the large text.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .background(Theme.abyss)
        .frame(maxWidth: .infinity)
    }

    // No custom preview: the sheet's header then shows the text itself, so
    // people see what they are about to send.
    private var shareButton: some View {
        ShareLink(item: store.snapshotText(clockStyle: clockStyle)) {
            Image(systemName: "square.and.arrow.up")
                .font(.title2.weight(.light))
                .foregroundColor(Theme.paper)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Share Times")
        .accessibilityHint("Shares the selected time in every city as text")
        .accessibilityIdentifier("shareTimes")
    }

    private var settingsButton: some View {
        Button(action: { store.isPresentingSettings = true }) {
            Image(systemName: "gearshape")
                .font(.title2.weight(.light))
                .foregroundColor(Theme.paper)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Settings")
    }

    private var addButton: some View {
        Button(action: { store.isPresentingCitySearch = true }) {
            Image(systemName: "plus")
                .font(.title2.weight(.light))
                .foregroundColor(Theme.paper)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Add City")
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
    /// In the planner the strip is gone; say how to scrub instead.
    var isPlanner = false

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
        .frame(maxWidth: isPlanner ? .infinity : 820)
        .frame(maxWidth: .infinity)
        .padding(.vertical, isPlanner ? 8 : 0)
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
        if isPlanner && store.isFollowingNow {
            return "Drag across the bands to scrub · \(stamp) your time"
        }
        return store.isFollowingNow ? "Now · \(stamp) your time" : "Pinned · \(stamp) your time"
    }
}
#endif

#Preview {
    ContentView()
        .environment(TimeZoneStore())
}
