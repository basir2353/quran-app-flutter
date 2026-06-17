import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:quran_app/core/errors/failures.dart';
import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/datasources/remote/prayer_times_remote_datasource.dart';
import 'package:quran_app/domain/entities/prayer_timings.dart';
import 'package:quran_app/domain/repositories/prayer_times_repository.dart';

class PrayerTimesRepositoryImpl implements PrayerTimesRepository {
  PrayerTimesRepositoryImpl({
    required PrayerTimesRemoteDataSource remoteDataSource,
  }) : _remote = remoteDataSource;

  final PrayerTimesRemoteDataSource _remote;

  @override
  ResultFuture<PrayerTimings> getTimings({
    required double latitude,
    required double longitude,
    String? date,
  }) async {
    try {
      final model = await _remote.getTimings(
        latitude: latitude,
        longitude: longitude,
        date: date,
      );
      final entity = PrayerTimings(
        date: model.date,
        fajr: model.fajr,
        dhuhr: model.dhuhr,
        asr: model.asr,
        maghrib: model.maghrib,
        isha: model.isha,
        sunrise: model.sunrise,
        sunset: model.sunset,
        timezone: model.timezone,
      );
      return Right(entity);
    } on DioException catch (e) {
      return Left(NetworkFailure(message: dioErrorMessage(e)));
    } on Exception catch (e) {
      return Left(NetworkFailure(message: e.toString()));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }
}
