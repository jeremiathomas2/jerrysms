import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Persistence for every JerrySMS entity.
///
/// Runs on top of sqflite on Android/iOS. On platforms where the sqflite
/// plugin has no implementation (e.g. Windows dev builds) [open] fails and
/// the app transparently continues in memory-only mode — all AppData
/// mutations no-op their DB writes.
class DatabaseService {
  DatabaseService._internal();
  static final DatabaseService instance = DatabaseService._internal();

  static const int _version = 4;
  static const String _fileName = 'jerry_sms.db';

  Database? _db;
  bool get isPersistent => _db != null && _db!.isOpen;

  Future<void> open() async {
    if (isPersistent) return;
    try {
      final dir = await getDatabasesPath();
      _db = await openDatabase(
        p.join(dir, _fileName),
        version: _version,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onOpen: _onOpen,
      );
    } catch (_) {
      // Unsupported platform or storage failure → memory-only mode.
      _db = null;
    }
  }

  /// Ensure cheap indexes exist on databases created by earlier versions too.
  Future<void> _onOpen(Database db) async {
    final batch = db.batch();
    batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_conversations_pinned ON conversations(pinned)');
    batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_conversations_archived ON conversations(archived)');
    batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_conversations_blocked ON conversations(blocked)');
    batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_campaigns_date ON campaigns(date)');
    await batch.commit(noResult: true);
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE contacts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        favorite INTEGER NOT NULL DEFAULT 0,
        saved INTEGER NOT NULL DEFAULT 1,
        avatar_color INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE conversations (
        id TEXT PRIMARY KEY,
        contact_name TEXT NOT NULL,
        phone TEXT NOT NULL,
        avatar_color INTEGER NOT NULL,
        is_saved INTEGER NOT NULL DEFAULT 1,
        pinned INTEGER NOT NULL DEFAULT 0,
        muted INTEGER NOT NULL DEFAULT 0,
        archived INTEGER NOT NULL DEFAULT 0,
        blocked INTEGER NOT NULL DEFAULT 0,
        unread_count INTEGER NOT NULL DEFAULT 0,
        draft TEXT NOT NULL DEFAULT ''
      )''');
    batch.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        conversation_id TEXT NOT NULL,
        body TEXT NOT NULL,
        direction INTEGER NOT NULL,
        status TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        sim_label TEXT NOT NULL DEFAULT 'SIM 1',
        read INTEGER NOT NULL DEFAULT 1,
        reply_to_id TEXT,
        reply_preview TEXT,
        reactions TEXT NOT NULL DEFAULT '',
        starred INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute(
        'CREATE INDEX idx_messages_conversation ON messages(conversation_id)');
    batch.execute('CREATE INDEX idx_messages_timestamp ON messages(timestamp)');
    batch.execute('''
      CREATE TABLE groups (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE group_members (
        id TEXT PRIMARY KEY,
        group_id TEXT NOT NULL,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        saved INTEGER NOT NULL DEFAULT 1
      )''');
    batch.execute(
        'CREATE INDEX idx_group_members_group ON group_members(group_id)');
    batch.execute('''
      CREATE TABLE campaigns (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        message TEXT NOT NULL,
        date INTEGER NOT NULL,
        recipients INTEGER NOT NULL DEFAULT 0,
        sent INTEGER NOT NULL DEFAULT 0,
        delivered INTEGER NOT NULL DEFAULT 0,
        failed INTEGER NOT NULL DEFAULT 0,
        pending INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'draft',
        recipients_json TEXT NOT NULL DEFAULT '[]'
      )''');
    batch.execute('''
      CREATE TABLE scheduled_messages (
        id TEXT PRIMARY KEY,
        recipient TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        message TEXT NOT NULL,
        when_at INTEGER NOT NULL,
        sent INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('CREATE TABLE blocked_numbers (phone TEXT PRIMARY KEY)');
    batch.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)');
    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // v1 (legacy JereSMS demo schema) is incompatible; demo data is reseeded.
    if (oldVersion < 2) {
      final batch = db.batch();
      for (final table in [
        'contacts',
        'conversations',
        'messages',
        'groups',
        'group_members',
        'campaigns',
        'scheduled_messages',
        'blocked_numbers',
        'settings'
      ]) {
        batch.execute('DROP TABLE IF EXISTS $table');
      }
      await batch.commit(noResult: true);
      await _onCreate(db, newVersion);
      return;
    }
    // v2 -> v3: reply threading + emoji reactions on messages.
    if (oldVersion < 3) {
      await _addColumnIfMissing(db, 'messages', 'reply_to_id', 'TEXT');
      await _addColumnIfMissing(db, 'messages', 'reply_preview', 'TEXT');
      await _addColumnIfMissing(
          db, 'messages', 'reactions', "TEXT NOT NULL DEFAULT ''");
    }
    // v3 -> v4: per-message starred flag (bulk select → Star).
    if (oldVersion < 4) {
      await _addColumnIfMissing(
          db, 'messages', 'starred', 'INTEGER NOT NULL DEFAULT 0');
    }
  }

  Future<void> _addColumnIfMissing(
      Database db, String table, String column, String definition) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final exists = info.any((row) => row['name'] == column);
    if (exists) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  // ---------------------------------------------------------------- loading

  Future<List<Map<String, Object?>>> query(String table,
      {String? orderBy}) async {
    final db = _db;
    if (db == null) return [];
    return db.query(table, orderBy: orderBy);
  }

  Future<Map<String, List<Map<String, Object?>>>> loadAll() async {
    // Independent reads can overlap; sqflite serializes on its background
    // isolate but this avoids eight round-trip waits in sequence.
    final results = await Future.wait([
      query('contacts'),
      query('conversations'),
      query('messages', orderBy: 'timestamp ASC'),
      query('groups'),
      query('group_members'),
      query('campaigns', orderBy: 'date DESC'),
      query('scheduled_messages', orderBy: 'when_at ASC'),
      query('blocked_numbers'),
    ]);
    return {
      'contacts': results[0],
      'conversations': results[1],
      'messages': results[2],
      'groups': results[3],
      'group_members': results[4],
      'campaigns': results[5],
      'scheduled_messages': results[6],
      'blocked_numbers': results[7],
    };
  }

  Future<bool> get isEmptyStore async {
    final db = _db;
    if (db == null) return false;
    final res = await db.rawQuery(
        "SELECT (SELECT COUNT(*) FROM contacts) + (SELECT COUNT(*) FROM conversations) + "
        "(SELECT COUNT(*) FROM groups) AS n");
    return ((res.first['n'] as int?) ?? 0) == 0;
  }

  // ------------------------------------------------------------- mutations

  Future<void> upsert(String table, Map<String, Object?> map) async {
    final db = _db;
    if (db == null) return;
    await db.insert(table, map,
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> upsertBatch(String table, List<Map<String, Object?>> maps) async {
    final db = _db;
    if (db == null || maps.isEmpty) return;
    final batch = db.batch();
    for (final m in maps) {
      batch.insert(table, m, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> delete(String table, String id) async {
    final db = _db;
    if (db == null) return;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> replaceMessages(
      String conversationId, List<Map<String, Object?>> maps) async {
    final db = _db;
    if (db == null) return;
    final batch = db.batch();
    batch.delete('messages',
        where: 'conversation_id = ?', whereArgs: [conversationId]);
    for (final m in maps) {
      batch.insert('messages', m, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteMembersOfGroup(String groupId) async {
    final db = _db;
    if (db == null) return;
    await db.delete('group_members', where: 'group_id = ?', whereArgs: [groupId]);
  }

  Future<void> deleteMessagesOfConversation(String conversationId) async {
    final db = _db;
    if (db == null) return;
    await db.delete('messages',
        where: 'conversation_id = ?', whereArgs: [conversationId]);
  }

  Future<void> addBlockedNumber(String phone) async {
    final db = _db;
    if (db == null) return;
    await db.insert('blocked_numbers', {'phone': phone},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removeBlockedNumber(String phone) async {
    final db = _db;
    if (db == null) return;
    await db.delete('blocked_numbers', where: 'phone = ?', whereArgs: [phone]);
  }

  // ---------------------------------------------------------------- settings

  Future<void> setSetting(String key, String value) async {
    final db = _db;
    if (db == null) return;
    await db.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, String>> getAllSettings() async {
    final db = _db;
    if (db == null) return {};
    final rows = await db.query('settings');
    return {
      for (final row in rows)
        row['key'] as String: row['value'] as String? ?? '',
    };
  }
}
