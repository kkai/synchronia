# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Synchrona is a time zone management app built with SwiftUI for iOS, macOS, and visionOS. It allows users to track time across multiple time zones with a clean, bold interface featuring:

- Real-time clock display for multiple cities
- Time projection slider to see future/past times across all zones
- City search and management
- Day/night indicators with sun/moon icons
- Color-coded local time zone (pink background)
- Context menu for removing cities

## Development Commands

### Building and Running
- Open the project in Xcode: `open Synchrona.xcodeproj`
- Build from command line: `xcodebuild -project Synchrona.xcodeproj -scheme Synchrona -configuration Debug build`
- Build for release: `xcodebuild -project Synchrona.xcodeproj -scheme Synchrona -configuration Release build`

### Testing
- Run tests from Xcode using Cmd+U
- UI tests (target `SynchronaUITests`, covers the bottom time-slider interaction): `xcodebuild test -project Synchrona.xcodeproj -scheme SynchronaUITests -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'`

## Project Structure

```
Synchrona/
├── Synchrona.xcodeproj/          # Xcode project file
└── Synchrona/                    # Main source directory
    ├── SynchronaApp.swift        # App entry point
    ├── ContentView.swift         # Main view with time zone list
    ├── Models.swift              # Data models for time zones and cities
    ├── TimeZoneCard.swift        # Individual time zone display component
    ├── TimeSlider.swift          # Time projection slider component
    ├── CitySearchView.swift      # City search and selection interface
    ├── Assets.xcassets/          # App icons and assets
    └── Synchrona.entitlements    # App sandbox entitlements
└── SynchronaUITests/             # XCUITest suite for the time slider interaction
    └── SynchronaUITests.swift
```

## Key Configuration

- **Bundle ID**: de.kaikunze.Synchrona
- **Development Team**: 8H42EZRCCP
- **Deployment Targets**: 
  - iOS 18.5+
  - macOS 15.5+
  - visionOS 2.5+
- **Swift Version**: 6.0
- **App Sandbox**: Enabled with read-only file access

## Architecture Notes

- **SwiftUI Framework**: Modern declarative UI with dark theme
- **MV pattern**: `TimeZoneStore` is `@Observable`, owned by the App and passed via `.environment`
- **Data Persistence**: UserDefaults for saving user's selected cities
- **Time Management**: Foundation's TimeZone and Date APIs for accurate time calculations
- **Multi-platform**: Supports iOS 18.5+, macOS 15.5+, and visionOS 2.5+
- **Real-time Updates**: Timer-based updates every minute for current time
- **Gesture Support**: Slider for time projection, context menus for city removal

## Key Components

- **CityTimeZone**: Core data model representing a city with timezone info
- **TimeZoneStore**: State management for cities list and time projection
- **TimeZoneCard**: UI component displaying time, city name, and day/night status
- **TimeSlider**: Interactive slider for projecting time across all zones
- **CitySearchView**: Modal interface for searching and adding new cities
- **WorldCity**: Static data for popular cities and their timezones