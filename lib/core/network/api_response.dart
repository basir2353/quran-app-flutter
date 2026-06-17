/// Generic API response wrapper
class ApiResponse<T> {
  final bool success;
  final T? data;
  final ApiError? error;

  ApiResponse({required this.success, this.data, this.error});

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic json)? fromJsonT,
  ) {
    return ApiResponse(
      success: json['success'] as bool,
      data: json['data'] != null && fromJsonT != null
          ? fromJsonT(json['data'])
          : json['data'] as T?,
      error: json['error'] != null
          ? ApiError.fromJson(json['error'] as Map<String, dynamic>)
          : null,
    );
  }

  bool get isSuccess => success && data != null;
  bool get isError => !success || error != null;
}

/// API error model
class ApiError {
  final int code;
  final String message;

  ApiError({required this.code, required this.message});

  factory ApiError.fromJson(Map<String, dynamic> json) {
    return ApiError(
      code: json['code'] as int,
      message: json['message'] as String,
    );
  }
}

/// Pagination model
class Pagination {
  final int perPage;
  final int currentPage;
  final int? nextPage;
  final int totalPages;
  final int totalRecords;

  Pagination({
    required this.perPage,
    required this.currentPage,
    this.nextPage,
    required this.totalPages,
    required this.totalRecords,
  });

  factory Pagination.fromJson(Map<String, dynamic> json) {
    return Pagination(
      perPage: json['per_page'] as int? ?? 10,
      currentPage: json['current_page'] as int? ?? 1,
      nextPage: json['next_page'] as int?,
      totalPages: json['total_pages'] as int? ?? 1,
      totalRecords: json['total_records'] as int? ?? 0,
    );
  }

  bool get hasNextPage => nextPage != null;
}
