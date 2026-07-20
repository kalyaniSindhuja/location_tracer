import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../services/battery_service.dart';
import '../services/location_service.dart';
import 'location_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final LocationService _locationService = LocationService();
  final DatabaseHelper _dbHelper = DatabaseHelper();
  
  bool _isTracking = false;
  int _batteryLevel = -2; // -2 for loading, -1 for N/A, >= 0 for percentage
  Map<String, dynamic>? _latestLocation;
  
  Timer? _batteryTimer;
  Timer? _statusCheckTimer;
  StreamSubscription? _serviceSubscription;
  
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    
    _checkServiceStatus();
    _fetchBatteryLevel();
    
    // Periodically fetch battery percentage (every 20 seconds)
    _batteryTimer = Timer.periodic(const Duration(seconds: 20), (timer) {
      _fetchBatteryLevel();
    });

    // Periodically check if background service is running to sync UI state
    _statusCheckTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _checkServiceStatus();
    });

    _setupServiceListener();
  }

  @override
  void dispose() {
    _batteryTimer?.cancel();
    _statusCheckTimer?.cancel();
    _serviceSubscription?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _checkServiceStatus() async {
    final isRunning = await FlutterBackgroundService().isRunning();
    if (isRunning != _isTracking) {
      setState(() {
        _isTracking = isRunning;
      });
      if (isRunning) {
        _loadLatestLocationFromDb();
      }
    }
  }

  Future<void> _loadLatestLocationFromDb() async {
    try {
      final locations = await _dbHelper.getLocations();
      if (locations.isNotEmpty) {
        setState(() {
          _latestLocation = locations.first;
        });
      }
    } catch (e) {
      print("Error loading latest location: $e");
    }
  }

  Future<void> _fetchBatteryLevel() async {
    try {
      final battery = await BatteryService.getBatteryPercentage();
      setState(() {
        _batteryLevel = battery;
      });
    } catch (e) {
      print("Error fetching battery: $e");
    }
  }

  void _setupServiceListener() {
    _serviceSubscription = FlutterBackgroundService().on('update').listen((event) {
      if (event != null && mounted) {
        setState(() {
          _latestLocation = event;
          _isTracking = true;
        });
      }
    });
  }

  Future<void> _startTracking() async {
    // 1. Request permissions (Notification, Foreground Location, Background Location)
    final hasPerm = await _locationService.requestPermissions();
    if (!hasPerm) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("All permissions (Location always & Notifications) are required for background tracking."),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    // 2. Start a new session in Database
    await _dbHelper.startNewSession();

    // 3. Start the background service
    final isStarted = await FlutterBackgroundService().startService();
    
    if (isStarted) {
      setState(() {
        _isTracking = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Background tracking started successfully"),
          backgroundColor: Colors.blueAccent,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to start background tracking service"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _stopTracking() async {
    // 1. End active session in Database
    await _dbHelper.endActiveSession();

    // 2. Tell background service to stop
    FlutterBackgroundService().invoke("stop");
    
    setState(() {
      _isTracking = false;
      _latestLocation = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Location tracking session saved & stopped"),
        backgroundColor: Colors.green,
      ),
    );
  }

  String _formatIsoTimestamp(String? isoString) {
    if (isoString == null) return "N/A";
    try {
      final dateTime = DateTime.parse(isoString);
      return DateFormat('hh:mm:ss a').format(dateTime.toLocal());
    } catch (e) {
      return isoString;
    }
  }

  IconData _getBatteryIcon(int level) {
    if (level < 0) return Icons.battery_unknown;
    if (level <= 15) return Icons.battery_alert;
    if (level <= 30) return Icons.battery_3_bar;
    if (level <= 60) return Icons.battery_5_bar;
    if (level <= 85) return Icons.battery_6_bar;
    return Icons.battery_full;
  }

  Color _getBatteryColor(int level) {
    if (level < 0) return Colors.grey;
    if (level <= 15) return Colors.redAccent;
    if (level <= 30) return Colors.orangeAccent;
    if (level <= 80) return Colors.blueAccent;
    return Colors.greenAccent;
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        cardTheme: const CardThemeData(
          color: Color(0xFF1E1E1E),
          elevation: 4,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF1E1E1E),
          elevation: 0,
          title: const Row(
            children: [
              Icon(Icons.location_searching, color: Colors.blueAccent),
              SizedBox(width: 10),
              Text(
                "Tracker Dashboard",
                style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.history_toggle_off, color: Colors.blueAccent),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LocationListScreen()),
                );
              },
              tooltip: "View History",
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Battery Percentage Card
              _buildBatteryCard(),
              const SizedBox(height: 20),

              // 2. Tracking Status Control Card
              _buildStatusCard(),
              const SizedBox(height: 20),

              // 3. Live Location Panel (if tracking)
              if (_isTracking && _latestLocation != null) _buildLiveLocationCard(),
              const SizedBox(height: 24),

              // 4. Quick Actions / Navigation
              _buildViewHistoryButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBatteryCard() {
    final batteryPercent = _batteryLevel >= 0
        ? "$_batteryLevel%"
        : (_batteryLevel == -1 ? "N/A" : "Loading...");
    final progressVal = _batteryLevel >= 0 ? _batteryLevel / 100.0 : 0.0;
    
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 70,
                  height: 70,
                  child: CircularProgressIndicator(
                    value: progressVal,
                    strokeWidth: 6,
                    backgroundColor: Colors.white10,
                    valueColor: AlwaysStoppedAnimation<Color>(_getBatteryColor(_batteryLevel)),
                  ),
                ),
                Icon(
                  _getBatteryIcon(_batteryLevel),
                  size: 32,
                  color: _getBatteryColor(_batteryLevel),
                ),
              ],
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "BATTERY STATUS",
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    batteryPercent,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Using native platform integration",
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "TRACKING ENGINE",
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isTracking ? "ACTIVE" : "INACTIVE",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: _isTracking ? Colors.blueAccent : Colors.grey,
                      ),
                    ),
                  ],
                ),
                if (_isTracking)
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.blueAccent.withOpacity(0.1 + (_pulseController.value * 0.15)),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.radar,
                          size: 32,
                          color: Colors.blueAccent.withOpacity(0.5 + (_pulseController.value * 0.5)),
                        ),
                      );
                    },
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_off_outlined,
                      size: 32,
                      color: Colors.grey,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              "Background tracking executes every 60 seconds even when minimized, screen is locked, or force-killed.",
              style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
            ),
            const Divider(color: Colors.white12, height: 32),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isTracking ? const Color(0xFF2C2C2C) : Colors.blueAccent,
                      foregroundColor: _isTracking ? Colors.grey : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text(
                      "START",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    onPressed: _isTracking ? null : _startTracking,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isTracking ? Colors.redAccent : const Color(0xFF2C2C2C),
                      foregroundColor: _isTracking ? Colors.white : Colors.grey,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.stop),
                    label: const Text(
                      "STOP",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    onPressed: _isTracking ? _stopTracking : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveLocationCard() {
    final lat = _latestLocation?['latitude'] as double?;
    final lng = _latestLocation?['longitude'] as double?;
    final acc = _latestLocation?['accuracy'] as double?;
    final timestamp = _latestLocation?['timestamp'] as String?;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.blueAccent.withOpacity(0.3), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.gps_fixed, color: Colors.blueAccent, size: 18),
                    SizedBox(width: 8),
                    Text(
                      "LATEST POSITION RECORDED",
                      style: TextStyle(
                        color: Colors.blueAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
                Text(
                  _formatIsoTimestamp(timestamp),
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildCoordinateColumn("LATITUDE", lat?.toStringAsFixed(6) ?? "Waiting..."),
                ),
                Container(width: 1, height: 40, color: Colors.white12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16.0),
                    child: _buildCoordinateColumn("LONGITUDE", lng?.toStringAsFixed(6) ?? "Waiting..."),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "GPS Precision: ${acc?.toStringAsFixed(1) ?? '0'} meters",
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    "SAVED TO DB",
                    style: TextStyle(color: Colors.greenAccent, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoordinateColumn(String title, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(color: Colors.grey, fontSize: 10, letterSpacing: 0.5),
        ),
        const SizedBox(height: 4),
        Text(
          val,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'Courier',
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildViewHistoryButton() {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.blueAccent,
        side: const BorderSide(color: Colors.blueAccent, width: 1.5),
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      icon: const Icon(Icons.map_outlined),
      label: const Text(
        "REVIEW RECORDED SESSIONS",
        style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LocationListScreen()),
        );
      },
    );
  }
}