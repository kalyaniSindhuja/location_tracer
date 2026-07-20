import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';

class LocationListScreen extends StatefulWidget {
  const LocationListScreen({super.key});

  @override
  State<LocationListScreen> createState() => _LocationListScreenState();
}

class _LocationListScreenState extends State<LocationListScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<Map<String, dynamic>> _sessions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() => _isLoading = true);
    try {
      final sessions = await _dbHelper.getSessions();
      setState(() {
        _sessions = sessions;
        _isLoading = false;
      });
    } catch (e) {
      print("Error loading sessions: $e");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteSession(int sessionId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("Delete Session", style: TextStyle(color: Colors.white)),
        content: const Text(
          "Are you sure you want to delete this session and all its recorded locations?",
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            child: const Text("Delete", style: TextStyle(color: Colors.redAccent)),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _dbHelper.deleteSession(sessionId);
      _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Session deleted successfully"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  String _formatDateTime(String? dateTimeStr) {
    if (dateTimeStr == null) return "Ongoing...";
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      return DateFormat('MMM dd, yyyy - hh:mm a').format(dateTime.toLocal());
    } catch (e) {
      return dateTimeStr;
    }
  }

  String _calculateDuration(String startTimeStr, String? endTimeStr) {
    try {
      final startTime = DateTime.parse(startTimeStr);
      final endTime = endTimeStr != null ? DateTime.parse(endTimeStr) : DateTime.now();
      final difference = endTime.difference(startTime);
      
      if (difference.inMinutes < 1) {
        return "${difference.inSeconds} sec";
      } else if (difference.inHours < 1) {
        return "${difference.inMinutes} min";
      } else {
        final hours = difference.inHours;
        final minutes = difference.inMinutes.remainder(60);
        return "${hours}h ${minutes}m";
      }
    } catch (e) {
      return "Unknown";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          elevation: 0,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Tracking Sessions", style: TextStyle(fontWeight: FontWeight.bold)),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadSessions,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.blueAccent))
            : _sessions.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_off, size: 64, color: Colors.grey.withOpacity(0.5)),
                        const SizedBox(height: 16),
                        const Text(
                          "No tracking sessions yet",
                          style: TextStyle(fontSize: 18, color: Colors.grey, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "Start tracking from the home screen.",
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _sessions.length,
                    itemBuilder: (context, index) {
                      final session = _sessions[index];
                      final sessionId = session['id'] as int;
                      final startTime = session['start_time'] as String;
                      final endTime = session['end_time'] as String?;
                      final isActive = (session['is_active'] as int) == 1;

                      return FutureBuilder<List<Map<String, dynamic>>>(
                        future: _dbHelper.getLocationsForSession(sessionId),
                        builder: (context, snapshot) {
                          final pointCount = snapshot.data?.length ?? 0;

                          return Card(
                            color: const Color(0xFF1E1E1E),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: isActive ? Colors.blueAccent.withOpacity(0.5) : Colors.transparent,
                                width: isActive ? 1.5 : 0,
                              ),
                            ),
                            margin: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SessionDetailScreen(
                                      sessionId: sessionId,
                                      sessionIndex: _sessions.length - index,
                                      startTime: startTime,
                                      endTime: endTime,
                                      isActive: isActive,
                                    ),
                                  ),
                                ).then((_) => _loadSessions());
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor: isActive
                                                  ? Colors.blueAccent.withOpacity(0.2)
                                                  : Colors.grey.withOpacity(0.1),
                                              child: Icon(
                                                isActive ? Icons.play_arrow : Icons.history,
                                                color: isActive ? Colors.blueAccent : Colors.grey,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Text(
                                              "Session #${_sessions.length - index}",
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Row(
                                          children: [
                                            if (isActive)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.blueAccent.withOpacity(0.2),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: const Row(
                                                  children: [
                                                    Icon(Icons.circle, size: 8, color: Colors.blueAccent),
                                                    SizedBox(width: 4),
                                                    Text(
                                                      "ACTIVE",
                                                      style: TextStyle(
                                                        color: Colors.blueAccent,
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                              onPressed: () => _deleteSession(sessionId),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const Divider(color: Colors.white12, height: 24),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text("STARTED", style: TextStyle(color: Colors.grey, fontSize: 10)),
                                            const SizedBox(height: 4),
                                            Text(_formatDateTime(startTime), style: const TextStyle(fontSize: 13, color: Colors.white70)),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            const Text("DURATION", style: TextStyle(color: Colors.grey, fontSize: 10)),
                                            const SizedBox(height: 4),
                                            Text(
                                              _calculateDuration(startTime, endTime),
                                              style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.bold),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          "$pointCount data points recorded",
                                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                                        ),
                                        const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
      ),
    );
  }
}

class SessionDetailScreen extends StatefulWidget {
  final int sessionId;
  final int sessionIndex;
  final String startTime;
  final String? endTime;
  final bool isActive;

  const SessionDetailScreen({
    super.key,
    required this.sessionId,
    required this.sessionIndex,
    required this.startTime,
    this.endTime,
    required this.isActive,
  });

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<Map<String, dynamic>> _locations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    setState(() => _isLoading = true);
    try {
      final locations = await _dbHelper.getLocationsForSession(widget.sessionId);
      setState(() {
        _locations = locations;
        _isLoading = false;
      });
    } catch (e) {
      print("Error loading locations: $e");
      setState(() => _isLoading = false);
    }
  }

  String _formatTimeOnly(String isoString) {
    try {
      final dateTime = DateTime.parse(isoString);
      return DateFormat('hh:mm:ss a').format(dateTime.toLocal());
    } catch (e) {
      return isoString;
    }
  }

  void _copyToClipboard(double lat, double lng) {
    Clipboard.setData(ClipboardData(text: "$lat, $lng"));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Coordinates copied: $lat, $lng"),
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text("Session #${widget.sessionIndex} Details"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLocations,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.blueAccent))
          : Column(
              children: [
                Container(
                  color: const Color(0xFF1E1E1E),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("SESSION STATUS", style: TextStyle(color: Colors.grey, fontSize: 10)),
                          const SizedBox(height: 4),
                          Text(
                            widget.isActive ? "ACTIVE" : "COMPLETED",
                            style: TextStyle(
                              color: widget.isActive ? Colors.blueAccent : Colors.greenAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text("TOTAL RECORDS", style: TextStyle(color: Colors.grey, fontSize: 10)),
                          const SizedBox(height: 4),
                          Text(
                            "${_locations.length} coordinates",
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _locations.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.gps_fixed, size: 48, color: Colors.grey.withOpacity(0.3)),
                              const SizedBox(height: 16),
                              const Text(
                                "No location points recorded yet",
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _locations.length,
                          itemBuilder: (context, index) {
                            final loc = _locations[index];
                            final lat = loc['latitude'] as double;
                            final lng = loc['longitude'] as double;
                            final acc = loc['accuracy'] as double;
                            final timestamp = loc['timestamp'] as String;
                            
                            // Visual indicator for timeline
                            final isFirst = index == 0;
                            final isLast = index == _locations.length - 1;

                            return IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Timeline path
                                  Column(
                                    children: [
                                      Container(
                                        width: 2,
                                        height: 12,
                                        color: isFirst ? Colors.transparent : Colors.blueAccent.withOpacity(0.5),
                                      ),
                                      Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: isFirst ? Colors.blueAccent : Colors.grey.withOpacity(0.5),
                                          shape: BoxShape.circle,
                                          boxShadow: isFirst
                                              ? [
                                                  BoxShadow(
                                                    color: Colors.blueAccent.withOpacity(0.5),
                                                    blurRadius: 6,
                                                    spreadRadius: 2,
                                                  )
                                                ]
                                              : null,
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          width: 2,
                                          color: isLast ? Colors.transparent : Colors.blueAccent.withOpacity(0.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 16),
                                  // Location card content
                                  Expanded(
                                    child: Card(
                                      color: const Color(0xFF1E1E1E),
                                      margin: const EdgeInsets.only(bottom: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Text(
                                                        _formatTimeOnly(timestamp),
                                                        style: const TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          color: Colors.white,
                                                          fontSize: 14,
                                                        ),
                                                      ),
                                                      if (isFirst) ...[
                                                        const SizedBox(width: 8),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: Colors.blueAccent.withOpacity(0.2),
                                                            borderRadius: BorderRadius.circular(4),
                                                          ),
                                                          child: const Text(
                                                            "LATEST",
                                                            style: TextStyle(
                                                              color: Colors.blueAccent,
                                                              fontSize: 8,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    "Lat: $lat\nLng: $lng",
                                                    style: const TextStyle(
                                                      fontFamily: 'Courier',
                                                      color: Colors.white70,
                                                      fontSize: 13,
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    "Accuracy: ${acc.toStringAsFixed(1)} m",
                                                    style: const TextStyle(
                                                      color: Colors.grey,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.copy_outlined, size: 20, color: Colors.blueAccent),
                                              onPressed: () => _copyToClipboard(lat, lng),
                                              tooltip: "Copy coordinates",
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}