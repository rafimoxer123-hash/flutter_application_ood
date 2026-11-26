import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_ood/core/services/local_app_storage.dart';

class OrderReview {
  final String orderId;
  final String warungName;
  final int rating;
  final String comment;
  final DateTime createdAt;

  const OrderReview({
    required this.orderId,
    required this.warungName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'warungName': warungName,
    'rating': rating,
    'comment': comment,
    'createdAt': createdAt.toIso8601String(),
  };

  factory OrderReview.fromJson(Map<String, dynamic> json) => OrderReview(
    orderId: json['orderId'] as String? ?? '',
    warungName: json['warungName'] as String? ?? '',
    rating: (json['rating'] as num?)?.toInt() ?? 0,
    comment: json['comment'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

/// Local review cache for the mobile demo; submit reviews to the API later.
class ReviewManager extends ChangeNotifier {
  static final ReviewManager instance = ReviewManager._internal();
  ReviewManager._internal();

  static const String _storageKey = 'order_reviews_v1';
  final Map<String, OrderReview> _reviewsByOrderId = {};

  OrderReview? reviewFor(String orderId) => _reviewsByOrderId[orderId];

  Future<void> loadFromStorage() async {
    final storedReviews = LocalAppStorage.readMapList(_storageKey);
    if (storedReviews != null) {
      _reviewsByOrderId
        ..clear()
        ..addEntries(
          storedReviews
              .map((json) {
                final review = OrderReview.fromJson(json);
                return MapEntry(review.orderId, review);
              })
              .where((entry) => entry.key.isNotEmpty),
        );
    }
    notifyListeners();
  }

  bool saveReview({
    required String orderId,
    required String warungName,
    required int rating,
    required String comment,
  }) {
    if (orderId.trim().isEmpty || rating < 1 || rating > 5) return false;

    _reviewsByOrderId[orderId] = OrderReview(
      orderId: orderId,
      warungName: warungName,
      rating: rating,
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    unawaited(_persist());
    notifyListeners();
    return true;
  }

  Future<void> _persist() => LocalAppStorage.writeMapList(
    _storageKey,
    _reviewsByOrderId.values.map((review) => review.toJson()).toList(),
  );
}
