import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/khatmah.dart';

abstract class KhatmahRepository {
  ResultFuture<Khatmah?> getActiveKhatmah();
  ResultFuture<int> createKhatmah(Khatmah khatmah);
  ResultFuture<void> updateCurrentPage(int id, int page);
  ResultFuture<void> updateStatus(int id, String status);
  ResultFuture<void> deleteKhatmah(int id);
}
