# Background Location Tracker - Hiring Challenge Submission

A highly optimized Flutter application that continuously tracks and records GPS coordinates every 60 seconds (supporting backgrounding, device lock, and app termination/force-kill on Android) and natively monitors battery levels via platform channels (Kotlin/Swift).

---

## 🏗️ Architecture Design

To ensure optimal separation of concerns, scalability, and robust background handling, the application is built using a **Layered & Service-Oriented Architecture** structured as follows:

```
lib/
├── database/
│   └── database_helper.dart      # Relational SQLite database management
├── models/
│   └── location_model.dart       # Structured coordinate representation
├── screens/
│   ├── home_screen.dart          # Obsidian cockpit UI dashboard
│   └── location_list_screen.dart # Sessions log list and location timelines
└── services/
    ├── background_service.dart   # Background Dart Isolate execution manager
    ├── battery_service.dart      # MethodChannel interface to native channels
    └── location_service.dart     # Sequential location permission handler
```

### 1. Presentation Layer (UI)
- **Dashboard**: Features circular battery metrics, a pulsing tracking status card, and immediate coordinate telemetry updates.
- **Sessions & Timelines**: Rather than displaying an endless flat list of locations, records are logically grouped by **Sessions**. Users can browse durations, check data point counts, delete historical sessions, and copy coordinates via a detailed timeline.

### 2. Service Layer (Business Logic)
- **Background Isolate Manager**: Manages configuration for the persistent service. It runs in a separate Dart isolate thread to ensure execution remains active even when the Flutter UI thread is suspended.
- **Location Permission Handler**: Orchestrates runtime location checks.
- **Platform Channel Interface**: Interacts with Swift and Kotlin APIs for battery levels.

### 3. Data Layer (Persistence)
- **SQLite Database**: Serves as the central repository for coordinate tracking and session state. Since SQLite is file-backed, both the UI isolate and background isolate can read/write data concurrently.

---

## 🛠️ Critical Design & Problem-Solving Decisions

### 1. Surviving Android App Termination (Force-Kill)
*   **Problem**: When users swipe away the application from the recents menu, the Flutter engine and Dart VM are terminated, killing standard timers.
*   **Solution**: We registered `BackgroundService` in `AndroidManifest.xml` with a `location` type foreground service. Configured with a persistent notification (holding a wake-lock), it tells the OS that the task is crucial. The background isolate runs on a sticky lifecycle, allowing it to survive app termination.

### 2. Preventing Location Permission Auto-Denial
*   **Problem**: In modern Android (10+) and iOS versions, requesting foreground and background location permissions simultaneously results in an automatic denial by the OS.
*   **Solution**: Implemented a **Sequential Permission Request Flow** in `location_service.dart`:
    1. Request notification permission (critical for foreground service visibility).
    2. Request foreground location permission.
    3. Only when both are granted, trigger the background location request (`Permission.locationAlways`).

### 3. Zero-Delay Initialization UX
*   **Problem**: If location polling is executed purely inside a 60-second timer loop, users must wait 60 seconds after tapping **START** before seeing any coordinate updates.
*   **Solution**: The service executes an immediate fetch upon startup to populate the DB and UI, and then schedules the 60-second periodic timer loop.

### 4. Pure Native Platform Channels (No Battery Plugins)
*   **Problem**: Challenge rules explicitly forbid third-party battery packages.
*   **Solution**: Implemented native code bindings:
    - **Kotlin (`MainActivity.kt`)**: Leverages `BatteryManager` and returns current battery capacity level.
    - **Swift (`AppDelegate.swift`)**: Activates `isBatteryMonitoringEnabled` on `UIDevice.current` and returns the percentage value.
    - **Simulator Handling**: Emulators don't have battery hardware and return `-1`. The Dart layer handles negative values by rendering `N/A` instead of a broken `0%`.

---

## 📋 Evaluation Criteria & Compliance

| Requirement | Compliance Implementation | Location in Code |
|---|---|---|
| **START/STOP Controls** | Buttons update the SQLite session tables and manage service state. | `home_screen.dart` |
| **Continuity in Background** | Configured iOS background modes and Android foreground service channels. | `AndroidManifest.xml` & `Info.plist` |
| **GPS & Location Fields** | Stores Latitude, Longitude, Timestamp, and Accuracy. | `database_helper.dart` |
| **60s Polling Rate** | Managed via a periodic Dart timer in the background isolate. | `background_service.dart` |
| **Local Storage** | Relational tables (`sessions` & `locations`) using `sqflite`. | `database_helper.dart` |
| **Battery percentage** | Native Swift & Kotlin code connected via `battery_channel`. | `MainActivity.kt` & `AppDelegate.swift` |
| **No Third-Party Battery Libs**| Written exclusively using native platform integration. | `MainActivity.kt` & `AppDelegate.swift` |

---

## 🚀 Setup & Execution Guide

### 1. Get Dependencies
Run this command in the project root folder to fetch Dart packages:
```bash
flutter pub get
```

### 2. Device Execution
Connect your target device (or emulator) and execute the run command:
```bash
flutter run
```
Accept permissions when starting tracking and select **"Allow all the time"** for background location permissions.
