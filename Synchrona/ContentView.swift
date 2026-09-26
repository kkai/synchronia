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

            TimeSlider(timeOffset: $store.timeOffset)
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
        .toolbar {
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
        .onAppear {
            updateSelectedTime()
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            updateSelectedTime()
        }
    }

    /// The rows.
    ///
    /// iOS uses a List, for swipe to delete and hold-and-drag to reorder, with
    /// insets, separators and row backgrounds stripped so the cards look as
    /// they did in 1.0: full-bleed blocks with a 1pt seam of `abyss` between.
    /// The Mac keeps 1.0's ScrollView, because a macOS List insets its rows
    /// whatever `listRowInsets` says, and the design is edge to edge; there,
    /// removal is Edit ▸ Remove City and the Delete key.
    @ViewBuilder
    private var cityList: some View {
        #if os(macOS)
        ScrollView {
            LazyVStack(spacing: 1) {
                ForEach(store.cities) { city in
                    row(for: city)
                        .onTapGesture { store.selectedCityID = city.id }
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
            referenceTime: store.selectedTime
        )
        .contentShape(Rectangle())
        .contextMenu {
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
                .font(Theme.light(30))
                .tracking(3)
                .foregroundColor(Theme.paper)

            Spacer()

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

    private func updateSelectedTime() {
        store.selectedTime = Date()
    }
}

#Preview {
    ContentView()
        .environment(TimeZoneStore())
}
