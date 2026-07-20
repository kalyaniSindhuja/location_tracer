import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  /// Checks if location permissions (both foreground and background) are granted.
  Future<bool> hasPermissions() async {
    final locationStatus = await Permission.location.status;
    final backgroundStatus = await Permission.locationAlways.status;
    
    // Notifications permission is important on Android 13+ for Foreground Service
    final notificationStatus = await Permission.notification.status;

    return locationStatus.isGranted && 
           backgroundStatus.isGranted && 
           notificationStatus.isGranted;
  }

  /// Sequential request flow for required permissions
  Future<bool> requestPermissions() async {
    // 1. Request Notification Permission first (especially for Android 13+)
    final notificationRequest = await Permission.notification.request();
    if (!notificationRequest.isGranted) {
      print("Notification permission denied");
      return false;
    }

    // 2. Request Foreground Location Permission
    final locationRequest = await Permission.location.request();
    if (!locationRequest.isGranted) {
      print("Foreground location permission denied");
      return false;
    }

    // 3. Request Background Location Permission
    // On Android, background location must be requested AFTER foreground location is granted.
    final backgroundRequest = await Permission.locationAlways.request();
    if (!backgroundRequest.isGranted) {
      print("Background location permission denied");
      return false;
    }

    return true;
  }

  /// Fetches the current device position
  Future<Position?> getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print("Location services are disabled.");
      return null;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        print("Location permissions are denied.");
        return null;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      print("Location permissions are permanently denied.");
      return null;
    } 

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 15),
    );
  }
}
