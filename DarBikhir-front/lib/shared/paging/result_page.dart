/// One page of results, as answered by every paged endpoint of the API.
class ResultPage<T> {
  const ResultPage({
    required this.items,
    required this.page,
    required this.total,
    required this.isLast,
  });

  factory ResultPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) readItem,
  ) =>
      ResultPage(
        items: (json['content'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(readItem)
            .toList(growable: false),
        page: (json['page'] as num).toInt(),
        total: (json['totalElements'] as num).toInt(),
        isLast: json['last'] == true,
      );

  final List<T> items;
  final int page;
  final int total;
  final bool isLast;
}
