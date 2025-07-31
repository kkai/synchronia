//
//  ContentView.swift
//  Synchrona
//
//  Created by kai on 30.07.25.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var store = TimeZoneStore()
    @State private var showingCitySearch = false
    @State private var scrollPosition: UUID?
    @State private var visibleCards: Set<UUID> = []
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(store.cities) { city in
                        TimeZoneCard(
                            city: city,
                            time: store.projectedTime,
                            referenceTime: store.selectedTime,
                            isVisible: visibleCards.contains(city.id)
                        )
                        .id(city.id)
                        .onAppear {
                            visibleCards.insert(city.id)
                        }
                        .onDisappear {
                            visibleCards.remove(city.id)
                        }
                        .contextMenu {
                            if !city.isLocal {
                                Button("Remove", role: .destructive) {
                                    store.removeCity(city)
                                }
                            }
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollPosition(id: $scrollPosition)
            
            TimeSlider(timeOffset: $store.timeOffset)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingCitySearch) {
            CitySearchView(store: store)
        }
        .onAppear {
            updateSelectedTime()
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            updateSelectedTime()
        }
        .onChange(of: scrollPosition) { _, newPosition in
            // Update visible cards when scroll position changes
            updateVisibleCardsTimer()
        }
        .onChange(of: visibleCards) { _, _ in
            // Restart timer for visible cards when visibility changes
            updateVisibleCardsTimer()
        }
    }
    
    private var header: some View {
        HStack {
            Text("synchrona")
                .font(.largeTitle)
                .fontWeight(.light)
                .foregroundColor(.white)
                .textCase(.lowercase)
            
            Spacer()
            
            Button(action: { showingCitySearch = true }) {
                Image(systemName: "plus")
                    .font(.title2)
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 15)
        .background(Color.black)
        .frame(maxWidth: .infinity)
    }
    
    private func updateSelectedTime() {
        store.selectedTime = Date()
    }
    
    private func updateVisibleCardsTimer() {
        // This function could be used to implement more sophisticated
        // per-card update logic based on visibility
        // For now, we maintain the global update approach but track visibility
    }
}

#Preview {
    ContentView()
}
