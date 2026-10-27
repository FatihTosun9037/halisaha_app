import 'package:flutter/material.dart';

import '../data/field_repository.dart';
import '../data/repository_exception.dart';
import '../models/field_review.dart';
import '../models/field_venue.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/design_system.dart';
import '../utils/date_format.dart';

class FieldDetailScreen extends StatefulWidget {
  const FieldDetailScreen({super.key, required this.field, this.repository});

  final FieldVenue field;
  final FieldRepository? repository;

  @override
  State<FieldDetailScreen> createState() => _FieldDetailScreenState();
}

class _FieldDetailScreenState extends State<FieldDetailScreen> {
  late final FieldRepository _fields;
  late FieldVenue _field;
  final _commentController = TextEditingController();
  List<FieldReview> _reviews = const [];
  int _rating = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fields = widget.repository ?? FieldRepository();
    _field = widget.field;
    _load();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reviews = await _fields.listReviews(_field.id);
      if (!mounted) return;
      FieldReview? own;
      for (final review in reviews) {
        if (review.userId == _fields.currentUserId) {
          own = review;
          break;
        }
      }
      setState(() {
        _reviews = reviews;
        if (own != null && _commentController.text.isEmpty) {
          _rating = own.rating;
          _commentController.text = own.body;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = userVisibleError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final average = await _fields.submitReview(
        fieldId: _field.id,
        rating: _rating,
        body: _commentController.text,
      );
      if (!mounted) return;
      setState(() => _field = _field.copyWith(rating: average));
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Yorumun kaydedildi.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_field);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_field.name)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Row(
              children: [
                Expanded(child: Text(_field.location, style: text.bodyLarge)),
                StatusBadge(
                  label: _field.isOpen ? 'Açık' : 'Kapalı',
                  tone: _field.isOpen ? StatusTone.positive : StatusTone.danger,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _field.rating <= 0
                  ? 'Henüz puan yok  ·  ${_field.hourlyFee}/saat'
                  : '${_field.rating.toStringAsFixed(1)} / 5  ·  ${_field.hourlyFee}/saat',
              style: text.titleMedium?.copyWith(color: context.palette.clay),
            ),
            const SizedBox(height: 20),
            Text('Puanın', style: text.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star yıldız',
                    onPressed: () => setState(() => _rating = star),
                    icon: Icon(
                      star <= _rating ? Icons.star : Icons.star_border,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? context.palette.gold
                          : context.palette.ink,
                    ),
                  ),
              ],
            ),
            TextField(
              controller: _commentController,
              minLines: 3,
              maxLines: 5,
              maxLength: 400,
              decoration: const InputDecoration(
                labelText: 'Yorum veya gereksinim',
                hintText: 'Örn. Akşam ışık zayıf, kaleci arıyoruz.',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving || _rating == 0 ? null : _submit,
              child: Text(_saving ? 'Kaydediliyor...' : 'Yorumu paylaş'),
            ),
            const SizedBox(height: 24),
            Text('Yorumlar', style: text.titleMedium),
            const SizedBox(height: 8),
            if (_loading)
              const SizedBox(height: 160, child: SkeletonList(count: 2))
            else if (_error != null)
              Text(_error!, style: TextStyle(color: context.palette.textSoft))
            else if (_reviews.isEmpty)
              Text(
                'İlk yorumu sen yaz.',
                style: TextStyle(color: context.palette.textSoft),
              )
            else
              for (final review in _reviews)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${review.displayName}  ·  ${review.rating}/5',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        formatMatchDate(review.createdAt),
                        style: TextStyle(
                          color: context.palette.textSoft,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(review.body),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
