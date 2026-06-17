import 'package:get_it/get_it.dart';
import 'package:quran_app/core/network/aladhan_api_service.dart';
import 'package:quran_app/core/network/api_service.dart';
import 'package:quran_app/core/services/adhan_notification_service.dart';
import 'package:quran_app/core/services/database_service.dart';
import 'package:quran_app/core/services/chat_notification_service.dart';
import 'package:quran_app/core/services/device_notification_service.dart';
import 'package:quran_app/core/services/ql_chat_notification_service.dart';
import 'package:quran_app/core/services/khatmah_notification_service.dart';
import 'package:quran_app/data/datasources/local/bookmark_local_datasource.dart';
import 'package:quran_app/data/datasources/local/dua_local_datasource.dart';
import 'package:quran_app/data/datasources/local/quran_local_datasource.dart';
import 'package:quran_app/data/datasources/local/khatmah_local_datasource.dart';
import 'package:quran_app/data/datasources/local/reading_progress_local_datasource.dart';
import 'package:quran_app/data/datasources/remote/prayer_times_remote_datasource.dart';
import 'package:quran_app/data/datasources/remote/quran_remote_datasource.dart';
import 'package:quran_app/data/repositories/bookmark_repository_impl.dart';
import 'package:quran_app/data/repositories/dua_repository_impl.dart';
import 'package:quran_app/data/repositories/khatmah_repository_impl.dart';
import 'package:quran_app/data/repositories/prayer_times_repository_impl.dart';
import 'package:quran_app/data/repositories/quran_repository_impl.dart';
import 'package:quran_app/data/repositories/reading_progress_repository_impl.dart';
import 'package:quran_app/domain/repositories/bookmark_repository.dart';
import 'package:quran_app/domain/repositories/dua_repository.dart';
import 'package:quran_app/domain/repositories/khatmah_repository.dart';
import 'package:quran_app/domain/repositories/prayer_times_repository.dart';
import 'package:quran_app/domain/repositories/quran_repository.dart';
import 'package:quran_app/domain/repositories/reading_progress_repository.dart';

final sl = GetIt.instance;

Future<void> initializeDependencies() async {
  // Core Services
  sl.registerLazySingleton<DatabaseService>(() => DatabaseService());
  sl.registerLazySingleton<AdhanNotificationService>(
    () => AdhanNotificationService(),
  );
  sl.registerLazySingleton<KhatmahNotificationService>(
    () => KhatmahNotificationService(),
  );
  sl.registerLazySingleton<DeviceNotificationService>(
    () => DeviceNotificationService(),
  );
  sl.registerLazySingleton<ChatNotificationService>(
    () => ChatNotificationService(sl<DeviceNotificationService>()),
  );
  sl.registerLazySingleton<QlChatNotificationService>(
    () => QlChatNotificationService(sl<DeviceNotificationService>()),
  );

  // Network Services
  sl.registerLazySingleton<ApiService>(() => ApiService());

  // Local Data Sources
  sl.registerLazySingleton<QuranLocalDataSource>(
    () => QuranLocalDataSourceImpl(databaseService: sl()),
  );

  sl.registerLazySingleton<BookmarkLocalDataSource>(
    () => BookmarkLocalDataSourceImpl(databaseService: sl()),
  );

  sl.registerLazySingleton<ReadingProgressLocalDataSource>(
    () => ReadingProgressLocalDataSourceImpl(databaseService: sl()),
  );

  sl.registerLazySingleton<DuaLocalDataSource>(
    () => DuaLocalDataSourceImpl(databaseService: sl()),
  );

  sl.registerLazySingleton<KhatmahLocalDataSource>(
    () => KhatmahLocalDataSourceImpl(databaseService: sl()),
  );

  // Remote Data Sources
  sl.registerLazySingleton<QuranRemoteDataSource>(
    () => QuranRemoteDataSourceImpl(apiService: sl()),
  );

  sl.registerLazySingleton<AladhanApiService>(() => AladhanApiService());
  sl.registerLazySingleton<PrayerTimesRemoteDataSource>(
    () => PrayerTimesRemoteDataSourceImpl(apiService: sl()),
  );

  // Repositories
  sl.registerLazySingleton<QuranRepository>(
    () => QuranRepositoryImpl(localDataSource: sl(), remoteDataSource: sl()),
  );

  sl.registerLazySingleton<BookmarkRepository>(
    () => BookmarkRepositoryImpl(localDataSource: sl()),
  );

  sl.registerLazySingleton<ReadingProgressRepository>(
    () => ReadingProgressRepositoryImpl(localDataSource: sl()),
  );

  sl.registerLazySingleton<DuaRepository>(
    () => DuaRepositoryImpl(localDataSource: sl()),
  );

  sl.registerLazySingleton<KhatmahRepository>(
    () => KhatmahRepositoryImpl(localDataSource: sl()),
  );

  sl.registerLazySingleton<PrayerTimesRepository>(
    () => PrayerTimesRepositoryImpl(remoteDataSource: sl()),
  );
}
