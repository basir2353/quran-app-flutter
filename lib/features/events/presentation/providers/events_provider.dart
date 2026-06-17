/// Riverpod providers for the Events feature.
/// Follows the same FutureProvider + StateNotifier patterns used in the rest of the app.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/events_service.dart';

// ─── Singleton service provider ───────────────────────────────────────────
final eventsServiceProvider = Provider<EventsService>((ref) => EventsService());

// ─── Published events list ────────────────────────────────────────────────
final publishedEventsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      return ref.watch(eventsServiceProvider).getPublishedEvents();
    });

// ─── Single event detail ──────────────────────────────────────────────────
final eventDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, eventId) {
      return ref.watch(eventsServiceProvider).getEventDetail(eventId);
    });

// ─── My tickets ───────────────────────────────────────────────────────────
final myTicketsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      return ref.watch(eventsServiceProvider).getMyTickets();
    });

// ─── Payment methods (for event ticket payment screen) ────────────────────
final eventPaymentMethodsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      return ref.watch(eventsServiceProvider).getPaymentMethods();
    });

// ─── Booking state notifier ───────────────────────────────────────────────

class BookingState {
  const BookingState({this.isLoading = false, this.booking, this.error});
  final bool isLoading;
  final Map<String, dynamic>? booking;
  final String? error;

  BookingState copyWith({
    bool? isLoading,
    Map<String, dynamic>? booking,
    String? error,
  }) {
    return BookingState(
      isLoading: isLoading ?? this.isLoading,
      booking: booking ?? this.booking,
      error: error,
    );
  }
}

class BookingNotifier extends StateNotifier<BookingState> {
  BookingNotifier(this._service) : super(const BookingState());
  final EventsService _service;

  Future<bool> bookTicket({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    String? paymentMethod,
    Map<String, String>? paymentMethodFields,
  }) async {
    state = const BookingState(isLoading: true);
    try {
      final booking = await _service.bookTicket(
        eventId: eventId,
        ticketTypeId: ticketTypeId,
        quantity: quantity,
        paymentMethod: paymentMethod,
        paymentMethodFields: paymentMethodFields,
      );
      state = BookingState(booking: booking);
      return true;
    } catch (e) {
      state = BookingState(error: _extractError(e));
      return false;
    }
  }

  void reset() => state = const BookingState();

  String _extractError(Object e) {
    final str = e.toString();
    // Dio error often contains the response body
    if (str.contains('"error"')) {
      final match = RegExp(r'"error":"([^"]+)"').firstMatch(str);
      if (match != null) return match.group(1)!;
    }
    return 'Booking failed. Please try again.';
  }
}

final bookingNotifierProvider =
    StateNotifierProvider.autoDispose<BookingNotifier, BookingState>((ref) {
      return BookingNotifier(ref.watch(eventsServiceProvider));
    });

// ─── Scanner state ────────────────────────────────────────────────────────

class ScannerLoginState {
  const ScannerLoginState({
    this.isLoading = false,
    this.isLoggedIn = false,
    this.token,
    this.scannerInfo,
    this.error,
  });
  final bool isLoading;
  final bool isLoggedIn;
  final String? token;
  final Map<String, dynamic>? scannerInfo;
  final String? error;
}

class ScannerLoginNotifier extends StateNotifier<ScannerLoginState> {
  ScannerLoginNotifier(this._service) : super(const ScannerLoginState());
  final EventsService _service;

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    state = const ScannerLoginState(isLoading: true);
    try {
      final data = await _service.scannerLogin(
        username: username,
        password: password,
      );
      state = ScannerLoginState(
        isLoggedIn: true,
        token: data['token'] as String?,
        scannerInfo: data['scanner'] as Map<String, dynamic>?,
      );
      return true;
    } catch (_) {
      state = const ScannerLoginState(
        error: 'Invalid credentials. Please try again.',
      );
      return false;
    }
  }

  Future<Map<String, dynamic>> scan(String ticketCode) async {
    if (state.token == null)
      return {'valid': false, 'message': 'Not logged in.'};
    return _service.verifyTicket(
      ticketCode: ticketCode,
      scannerToken: state.token!,
    );
  }

  void logout() => state = const ScannerLoginState();
}

final scannerLoginProvider =
    StateNotifierProvider<ScannerLoginNotifier, ScannerLoginState>((ref) {
      return ScannerLoginNotifier(ref.watch(eventsServiceProvider));
    });
