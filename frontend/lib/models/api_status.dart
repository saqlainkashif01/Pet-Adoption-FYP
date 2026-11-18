class ApiStatus {
  dynamic data;
  String? error;
  String errorCode;
  int? statusCode;
  ApiStatus({this.data, required this.errorCode, this.error, this.statusCode});

  T dataAs<T>(T Function(Map<String, dynamic>) factory) {
    final value =
        data is List && (data as List).isNotEmpty ? (data as List).first : data;
    if (value is Map) return factory(Map<String, dynamic>.from(value));
    if (data is T) return data as T;
    throw const FormatException('Expected an API object');
  }
}
