enum ReplyFilter {
  praise('칭찬'),
  complaint('불만'),
  severe('심각한 불만'),
  request('요구'),
  urgent('긴급'),
  taste('맛'),
  hygiene('위생');

  const ReplyFilter(this.label);
  final String label;
}

class ReplyRecord {
  const ReplyRecord({
    required this.id,
    required this.review,
    required this.reply,
    required this.createdAt,
    required this.situation,
    required this.category,
    this.urgent = false,
    this.rating,
  });

  final String id;
  final String review;
  final String reply;
  final DateTime createdAt;
  final ReplyFilter situation;
  final String category;
  final bool urgent;
  final int? rating;
}

class ReplyQuery {
  const ReplyQuery({this.keyword = '', this.filters = const {}});
  final String keyword;
  final Set<ReplyFilter> filters;
  bool get isUnrestricted => keyword.isEmpty && filters.isEmpty;
}
