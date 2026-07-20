import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await initDB();
    return _database!;
  }

  Future<Database> initDB() async {
    String path = join(await getDatabasesPath(), "location_tracker.db");
    
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // Create sessions table
        await db.execute('''
          CREATE TABLE sessions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            start_time TEXT,
            end_time TEXT,
            is_active INTEGER
          )
        ''');

        // Create locations table
        await db.execute('''
          CREATE TABLE locations(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            session_id INTEGER,
            latitude REAL,
            longitude REAL,
            accuracy REAL,
            timestamp TEXT,
            FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE CASCADE
          )
        ''');
        
        print("Database tables created successfully.");
      },
    );
  }

  // --- Session Methods ---

  Future<int> startNewSession() async {
    final db = await database;
    
    // First, end any active sessions just in case to maintain consistency
    await endActiveSession();
    
    int id = await db.insert("sessions", {
      "start_time": DateTime.now().toString(),
      "end_time": null,
      "is_active": 1,
    });
    
    print("Started new session with ID: $id");
    return id;
  }

  Future<void> endActiveSession() async {
    final db = await database;
    await db.update(
      "sessions",
      {
        "end_time": DateTime.now().toString(),
        "is_active": 0,
      },
      where: "is_active = ?",
      whereArgs: [1],
    );
    print("Ended active session.");
  }

  Future<Map<String, dynamic>?> getActiveSession() async {
    final db = await database;
    List<Map<String, dynamic>> results = await db.query(
      "sessions",
      where: "is_active = ?",
      whereArgs: [1],
      limit: 1,
    );
    if (results.isNotEmpty) {
      return results.first;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getSessions() async {
    final db = await database;
    return await db.query("sessions", orderBy: "id DESC");
  }

  Future<void> deleteSession(int sessionId) async {
    final db = await database;
    // SQLite foreign key cascade delete will delete locations if configured, 
    // but to be absolutely safe across all SQLite builds, we delete manually too.
    await db.delete("locations", where: "session_id = ?", whereArgs: [sessionId]);
    await db.delete("sessions", where: "id = ?", whereArgs: [sessionId]);
    print("Deleted session $sessionId and its locations.");
  }

  // --- Location Methods ---

  Future<int> insertLocation(Map<String, dynamic> data) async {
    final db = await database;
    
    // If no session_id is provided, look for the active session
    Map<String, dynamic> locationData = Map.from(data);
    if (!locationData.containsKey("session_id")) {
      final activeSession = await getActiveSession();
      if (activeSession != null) {
        locationData["session_id"] = activeSession["id"];
      } else {
        // Fallback: create a default active session if none exists
        int newSessionId = await startNewSession();
        locationData["session_id"] = newSessionId;
      }
    }
    
    int id = await db.insert("locations", locationData);
    print("Inserted location ID $id: $locationData");
    return id;
  }

  Future<List<Map<String, dynamic>>> getLocations() async {
    final db = await database;
    return await db.query("locations", orderBy: "id DESC");
  }

  Future<List<Map<String, dynamic>>> getLocationsForSession(int sessionId) async {
    final db = await database;
    return await db.query(
      "locations",
      where: "session_id = ?",
      whereArgs: [sessionId],
      orderBy: "id DESC",
    );
  }
}