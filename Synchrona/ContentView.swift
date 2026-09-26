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
    @EnvironmentObject private var store: TimeZoneStore

    var body: some View {
        VStack(spacing: 0) {
            // The Mac window already has a title bar saying "Synchrona"; a
            // wordmark one row below it made the window say its own name twice.
            // On iOS there is no title bar, so the wordmark is the only thing
            // naming the app and stays.
            #if !os(macOS)
            header
            #endif

            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(store.cities) { city in
                        TimeZoneCard(
                            city: city,
                            time: store.projectedTime,
                            referenceTime: store.selectedTime
                        )
                        .contentShape(Rectangle())
                        #if os(macOS)
                        // Click to select, so Edit ▸ Remove City and the Delete
                        // key have something to act on. iOS keeps the context
                        // menu as the only removal route.
                        .onTapGesture { store.selectedCityID = city.id }
                        .overlay(alignment: .leading) {
                            if store.selectedCityID == city.id {
                                Rectangle()
                                    .fill(city.isLocal ? Theme.onMeridian : Theme.meridian)
                                    .frame(width: 3)
                            }
                        }
                        #endif
                        .contextMenu {
                            if !city.isLocal {
                                Button("Remove", role: .destructive) {
                                    store.removeCity(city)
                                }
                            }
                        }
                    }
                }
            }

            TimeSlider(timeOffset: $store.timeOffset)
        }
        .background(Theme.abyss)
        .sheet(isPresented: $store.isPresentingCitySearch) {
            CitySearchView(store: store)
        }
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

    #if !os(macOS)
    private var header: some View {
        HStack {
            Text("synchrona")
                .font(Theme.light(30))
                .tracking(3)
                .foregroundColor(Theme.paper)

            Spacer()

            Button(action: { store.isPresentingCitySearch = true }) {
                Image(systemName: "plus")
                    .font(.title2.weight(.light))
                    .foregroundColor(Theme.paper)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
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
        .environmentObject(TimeZoneStore())
}
