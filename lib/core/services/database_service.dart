import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/core/errors/exceptions.dart' as app_exceptions;

class DatabaseService {
  static Database? _database;
  static final DatabaseService _instance = DatabaseService._internal();

  factory DatabaseService() => _instance;

  DatabaseService._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    try {
      final databasesPath = await getDatabasesPath();
      final path = join(databasesPath, AppConstants.databaseName);

      return await openDatabase(
        path,
        version: AppConstants.databaseVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onConfigure: _onConfigure,
      );
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to initialize database: $e',
      );
    }
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE surahs (
        id INTEGER PRIMARY KEY,
        name_arabic TEXT NOT NULL,
        name_english TEXT NOT NULL,
        name_english_translation TEXT,
        revelation_type TEXT NOT NULL,
        ayah_count INTEGER NOT NULL,
        juz_start INTEGER,
        page_start INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE ayahs (
        id INTEGER PRIMARY KEY,
        surah_id INTEGER NOT NULL,
        ayah_number INTEGER NOT NULL,
        ayah_number_in_surah INTEGER NOT NULL,
        text_arabic TEXT NOT NULL,
        text_uthmani TEXT,
        text_simple TEXT,
        page INTEGER NOT NULL,
        juz INTEGER NOT NULL,
        hizb INTEGER,
        sajda INTEGER DEFAULT 0,
        FOREIGN KEY (surah_id) REFERENCES surahs (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE translations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ayah_id INTEGER NOT NULL,
        language_code TEXT NOT NULL,
        translator TEXT,
        text TEXT NOT NULL,
        FOREIGN KEY (ayah_id) REFERENCES ayahs (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah_id INTEGER NOT NULL,
        ayah_id INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        note TEXT,
        FOREIGN KEY (surah_id) REFERENCES surahs (id),
        FOREIGN KEY (ayah_id) REFERENCES ayahs (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE reading_progress (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah_id INTEGER NOT NULL,
        ayah_id INTEGER NOT NULL,
        page INTEGER NOT NULL,
        juz INTEGER NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (surah_id) REFERENCES surahs (id),
        FOREIGN KEY (ayah_id) REFERENCES ayahs (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE audio_downloads (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah_id INTEGER NOT NULL,
        reciter_id TEXT NOT NULL,
        file_path TEXT NOT NULL,
        downloaded_at TEXT NOT NULL,
        FOREIGN KEY (surah_id) REFERENCES surahs (id)
      )
    ''');

    // Dua categories table
    await db.execute('''
      CREATE TABLE dua_categories (
        id INTEGER PRIMARY KEY,
        name_arabic TEXT NOT NULL,
        name_english TEXT NOT NULL,
        icon TEXT,
        dua_count INTEGER DEFAULT 0
      )
    ''');

    // Duas table
    await db.execute('''
      CREATE TABLE duas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        order_index INTEGER NOT NULL,
        arabic_text TEXT NOT NULL,
        translation TEXT,
        transliteration TEXT,
        reference TEXT,
        repeat_count INTEGER DEFAULT 1,
        fadl TEXT,
        audio_url TEXT,
        type INTEGER DEFAULT 0,
        FOREIGN KEY (category_id) REFERENCES dua_categories (id)
      )
    ''');

    // Favorite duas table
    await db.execute('''
      CREATE TABLE favorite_duas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        dua_id INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (dua_id) REFERENCES duas (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE khatmah (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        duration_days INTEGER NOT NULL,
        pages_per_day INTEGER NOT NULL,
        start_date TEXT NOT NULL,
        current_page INTEGER NOT NULL DEFAULT 1,
        reminder_times TEXT NOT NULL DEFAULT '[]',
        status TEXT NOT NULL DEFAULT 'active',
        created_at TEXT NOT NULL
      )
    ''');

    // Create indexes for better query performance
    await db.execute('CREATE INDEX idx_ayahs_surah_id ON ayahs (surah_id)');
    await db.execute('CREATE INDEX idx_ayahs_page ON ayahs (page)');
    await db.execute('CREATE INDEX idx_ayahs_juz ON ayahs (juz)');
    await db.execute(
      'CREATE INDEX idx_translations_ayah_id ON translations (ayah_id)',
    );
    await db.execute(
      'CREATE INDEX idx_bookmarks_surah_id ON bookmarks (surah_id)',
    );
    await db.execute(
      'CREATE INDEX idx_bookmarks_ayah_id ON bookmarks (ayah_id)',
    );
    await db.execute('CREATE INDEX idx_duas_category_id ON duas (category_id)');
    await db.execute(
      'CREATE INDEX idx_favorite_duas_dua_id ON favorite_duas (dua_id)',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add duas tables
      await db.execute('''
        CREATE TABLE IF NOT EXISTS dua_categories (
          id INTEGER PRIMARY KEY,
          name_arabic TEXT NOT NULL,
          name_english TEXT NOT NULL,
          icon TEXT,
          dua_count INTEGER DEFAULT 0
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS duas (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          category_id INTEGER NOT NULL,
          order_index INTEGER NOT NULL,
          arabic_text TEXT NOT NULL,
          translation TEXT,
          transliteration TEXT,
          reference TEXT,
          repeat_count INTEGER DEFAULT 1,
          fadl TEXT,
          audio_url TEXT,
          type INTEGER DEFAULT 0,
          FOREIGN KEY (category_id) REFERENCES dua_categories (id)
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS favorite_duas (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          dua_id INTEGER NOT NULL,
          created_at TEXT NOT NULL,
          FOREIGN KEY (dua_id) REFERENCES duas (id)
        )
      ''');

      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_duas_category_id ON duas (category_id)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_favorite_duas_dua_id ON favorite_duas (dua_id)',
      );
    }

    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS khatmah (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          duration_days INTEGER NOT NULL,
          pages_per_day INTEGER NOT NULL,
          start_date TEXT NOT NULL,
          current_page INTEGER NOT NULL DEFAULT 1,
          reminder_times TEXT NOT NULL DEFAULT '[]',
          status TEXT NOT NULL DEFAULT 'active',
          created_at TEXT NOT NULL
        )
      ''');
    }
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  // Generic CRUD operations
  Future<int> insert(String table, Map<String, dynamic> data) async {
    try {
      final db = await database;
      return await db.insert(
        table,
        data,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to insert into $table: $e',
      );
    }
  }

  Future<int> insertBatch(
    String table,
    List<Map<String, dynamic>> dataList,
  ) async {
    try {
      final db = await database;
      final batch = db.batch();
      for (final data in dataList) {
        batch.insert(table, data, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final results = await batch.commit(noResult: false);
      return results.length;
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to batch insert into $table: $e',
      );
    }
  }

  Future<List<Map<String, dynamic>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    try {
      final db = await database;
      return await db.query(
        table,
        distinct: distinct,
        columns: columns,
        where: where,
        whereArgs: whereArgs,
        groupBy: groupBy,
        having: having,
        orderBy: orderBy,
        limit: limit,
        offset: offset,
      );
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to query $table: $e',
      );
    }
  }

  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    try {
      final db = await database;
      return await db.rawQuery(sql, arguments);
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to execute raw query: $e',
      );
    }
  }

  Future<int> update(
    String table,
    Map<String, dynamic> data, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    try {
      final db = await database;
      return await db.update(table, data, where: where, whereArgs: whereArgs);
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to update $table: $e',
      );
    }
  }

  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    try {
      final db = await database;
      return await db.delete(table, where: where, whereArgs: whereArgs);
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to delete from $table: $e',
      );
    }
  }

  Future<int> count(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM $table${where != null ? ' WHERE $where' : ''}',
        whereArgs,
      );
      return Sqflite.firstIntValue(result) ?? 0;
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to count $table: $e',
      );
    }
  }

  Future<bool> tableExists(String tableName) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        [tableName],
      );
      return result.isNotEmpty;
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to check if table exists: $e',
      );
    }
  }

  Future<bool> hasData(String table) async {
    final rowCount = await count(table);
    return rowCount > 0;
  }

  Future<bool> hasCompleteQuranData() async {
    final surahCount = await count('surahs');
    final ayahCount = await count('ayahs');
    // Complete Quran has 114 surahs and 6236 ayahs
    return surahCount >= 114 && ayahCount >= 6236;
  }

  Future<void> clearQuranData() async {
    try {
      final db = await database;
      await db.delete('ayahs');
      await db.delete('surahs');
    } catch (e) {
      throw app_exceptions.DatabaseException(
        message: 'Failed to clear Quran data: $e',
      );
    }
  }
}
