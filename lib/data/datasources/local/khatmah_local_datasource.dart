import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/services/database_service.dart';
import 'package:quran_app/data/models/khatmah_model.dart';

abstract class KhatmahLocalDataSource {
  Future<KhatmahModel?> getActiveKhatmah();
  Future<int> createKhatmah(KhatmahModel khatmah);
  Future<void> updateCurrentPage(int id, int page);
  Future<void> updateStatus(int id, String status);
  Future<void> deleteKhatmah(int id);
}

class KhatmahLocalDataSourceImpl implements KhatmahLocalDataSource {
  final DatabaseService _databaseService;

  KhatmahLocalDataSourceImpl({required DatabaseService databaseService})
    : _databaseService = databaseService;

  @override
  Future<KhatmahModel?> getActiveKhatmah() async {
    try {
      final results = await _databaseService.query(
        'khatmah',
        where: 'status = ?',
        whereArgs: ['active'],
        orderBy: 'created_at DESC',
        limit: 1,
      );
      if (results.isEmpty) return null;
      return KhatmahModel.fromJson(results.first);
    } catch (e) {
      throw DatabaseException(message: 'Failed to get active khatmah: $e');
    }
  }

  @override
  Future<int> createKhatmah(KhatmahModel khatmah) async {
    try {
      return await _databaseService.insert('khatmah', khatmah.toJson());
    } catch (e) {
      throw DatabaseException(message: 'Failed to create khatmah: $e');
    }
  }

  @override
  Future<void> updateCurrentPage(int id, int page) async {
    try {
      await _databaseService.update(
        'khatmah',
        {'current_page': page},
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw DatabaseException(message: 'Failed to update khatmah page: $e');
    }
  }

  @override
  Future<void> updateStatus(int id, String status) async {
    try {
      await _databaseService.update(
        'khatmah',
        {'status': status},
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw DatabaseException(message: 'Failed to update khatmah status: $e');
    }
  }

  @override
  Future<void> deleteKhatmah(int id) async {
    try {
      await _databaseService.delete(
        'khatmah',
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw DatabaseException(message: 'Failed to delete khatmah: $e');
    }
  }
}
