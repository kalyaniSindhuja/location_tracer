import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_background_service_android/flutter_background_service_android.dart';
import 'package:geolocator/geolocator.dart';
import '../database/database_helper.dart';

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'location_channel',
      initialNotificationTitle: 'Location Tracker',
      initialNotificationContent: 'Initializing GPS tracking...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onForeground,
      onBackground: onBackground,
    ),
  );
}

@pragma('vm:entry-point')
void onForeground(ServiceInstance service) {
  print("Background service onForeground");
}

@pragma('vm:entry-point')
bool onBackground(ServiceInstance service) {
  print("Background service onBackground");
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  // Ensure plugins are initialized in this isolate
  DartPluginRegistrant.ensureInitialized();
  WidgetsFlutterBinding.ensureInitialized();

  print("Background service isolate started.");

  // Helper to fetch and record location
  Future<void> fetchAndRecordLocation() async {
    try {
      print("Fetching location inside background service...");
      
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print("Geolocator service is disabled.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        print("Geolocator permission is denied inside background service.");
        // Attempt to request permission if denied (though in background it might fail, Main UI should handle it)
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      print("Fetched position: ${position.latitude}, ${position.longitude}");

      // Save to SQLite
      final dbHelper = DatabaseHelper();
      final activeSession = await dbHelper.getActiveSession();
      int? sessionId = activeSession?['id'];
      
      // If there is no active session, start one so we don't lose data
      if (sessionId == null) {
        sessionId = await dbHelper.startNewSession();
      }

      await dbHelper.insertLocation({
        'session_id': sessionId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'timestamp': DateTime.now().toIso8601String(),
      });

      // Update Foreground Notification on Android
      if (service is AndroidServiceInstance) {
        if (await service.isForegroundService()) {
          service.setForegroundNotificationInfo(
            title: "Location Tracking Active",
            content: "Lat: ${position.latitude.toStringAsFixed(5)}, Lng: ${position.longitude.toStringAsFixed(5)} (Acc: ${position.accuracy.toStringAsFixed(1)}m)",
          );
        }
      }

      // Invoke update event to send back to UI (if app is running)
      service.invoke('update', {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'timestamp': DateTime.now().toIso8601String(),
        'session_id': sessionId,
      });

    } catch (e) {
      print("Error fetching location in service: $e");
    }
  }

  // Fetch location immediately on start
  await fetchAndRecordLocation();

  // Set up 60-second periodic timer
  Timer? timer = Timer.periodic(const Duration(seconds: 60), (t) async {
    await fetchAndRecordLocation();
  });

  // Listen for the stop command from UI
  service.on('stop').listen((event) {
    print("Received stop command in background service.");
    timer?.cancel();
    service.stopSelf();
  });
}