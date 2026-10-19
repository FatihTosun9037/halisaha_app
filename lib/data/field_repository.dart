import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/field_review.dart';
import '../models/field_venue.dart';
import '../utils/field_search.dart';
import 'list_page.dart';
import 'repository_exception.dart';

class FieldRepository {
  FieldRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<ListPage<FieldVenue>> listFields({
    int offset = 0,
    String query = '',
  }) async {
    return guardRepositoryCall(() async {
      final filter = fieldSearchOrFilter(query);
      var request = _client.from('fields').select();
      if (filter != null) {
        request = request.or(filter);
      }
      final rows = await request
          .order('name')
          .order('id')
          .range(offset, inclusiveRangeEnd(offset));
      return ListPage.fromFetched(mapRows(rows, FieldVenue.fromJson));
    }, 'Saha listesi yüklenemedi.');
  }

  Future<List<FieldVenue>> nearbyFields({
    required double latitude,
    required double longitude,
    int limit = 8,
  }) async {
    return guardRepositoryCall(() async {
      final rows = await _client.rpc(
        'nearest_fields',
        params: {
          'p_latitude': latitude,
          'p_longitude': longitude,
          'p_limit': limit,
        },
      );
      return mapRows(rows, FieldVenue.fromJson);
    }, 'Yakındaki sahalar yüklenemedi.');
  }

  Future<List<FieldReview>> listReviews(String fieldId) async {
    return guardRepositoryCall(() async {
      final rows = await _client
          .from('field_reviews')
          .select('user_id, rating, body, created_at, profiles(display_name)')
          .eq('field_id', fieldId)
          .order('created_at', ascending: false);
      return mapRows(rows, FieldReview.fromJson);
    }, 'Saha yorumları yüklenemedi.');
  }

  Future<double> submitReview({
    required String fieldId,
    required int rating,
    required String body,
  }) async {
    final trimmed = body.trim();
    if (rating < 1 || rating > 5) {
      throw const AppRepositoryException('Puan 1 ile 5 arasında olmalıdır.');
    }
    if (trimmed.length < 3 || trimmed.length > 400) {
      throw const AppRepositoryException(
        'Yorum 3 ile 400 karakter arasında olmalıdır.',
      );
    }

    return guardRepositoryCall(() async {
      final average = await _client.rpc(
        'submit_field_review',
        params: {
          'p_field_id': fieldId,
          'p_rating': rating,
          'p_body': trimmed,
        },
      );
      return (average as num?)?.toDouble() ?? 0;
    }, 'Saha yorumu kaydedilemedi.');
  }
}
