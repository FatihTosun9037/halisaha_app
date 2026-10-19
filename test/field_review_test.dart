import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/field_review.dart';

void main() {
  test('saha yorumu profil adını okur', () {
    final review = FieldReview.fromJson({
      'user_id': 'u1',
      'rating': 4,
      'body': 'Akşam ışık zayıf.',
      'created_at': '2026-10-07T18:00:00.000Z',
      'profiles': {'display_name': 'Ali'},
    });

    expect(review.displayName, 'Ali');
    expect(review.rating, 4);
    expect(review.body, 'Akşam ışık zayıf.');
  });
}
