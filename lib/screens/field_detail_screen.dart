import 'package:material_ui/material_ui.dart';

import '../data/field_repository.dart';
import '../data/repository_exception.dart';
import '../models/field_review.dart';
import '../models/field_venue.dart';
import '../theme/app_theme.dart';
import '../widgets/design_system.dart';
import '../widgets/list_group.dart';
import '../widgets/pitch_badge.dart';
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
            // Özet: konum ve üç bilgi (puan, saatlik ücret, durum).
            Container(
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(AppTheme.radius),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const PitchBadge(size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _field.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(_field.location, style: text.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(height: 1, color: context.palette.line),
                  const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        _Fact(
                          value: _field.rating > 0
                              ? _field.rating.toStringAsFixed(1)
                              : '–',
                          label: 'Puan',
                          color: context.palette.gold,
                        ),
                        VerticalDivider(color: context.palette.line, width: 1),
                        _Fact(value: _field.hourlyFee.trim().isEmpty ? '–' : _field.hourlyFee.trim(), label: 'Saatlik'),
                        VerticalDivider(color: context.palette.line, width: 1),
                        _Fact(
                          value: _field.isOpen ? 'Açık' : 'Kapalı',
                          label: 'Durum',
                          color: _field.isOpen
                              ? context.palette.turf
                              : context.palette.danger,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const SectionLabel('Puanla ve yorum yaz'),
            Container(
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(AppTheme.radius),
              ),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var star = 1; star <= 5; star++)
                        IconButton(
                          tooltip: '$star yıldız',
                          iconSize: 32,
                          onPressed: () => setState(() => _rating = star),
                          icon: AnimatedSwitcher(
                            duration: AppMotion.fast,
                            child: Icon(
                              star <= _rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              key: ValueKey(star <= _rating),
                              color: star <= _rating
                                  ? context.palette.gold
                                  : context.palette.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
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
                  const SizedBox(height: 4),
                  FilledButton(
                    onPressed: _saving || _rating == 0 ? null : _submit,
                    child: Text(_saving ? 'Kaydediliyor...' : 'Yorumu paylaş'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SectionLabel(
              _reviews.isEmpty ? 'Yorumlar' : 'Yorumlar (${_reviews.length})',
            ),
            if (_loading)
              const SkeletonList(
                count: 2,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
              )
            else if (_error != null)
              Text(_error!, style: TextStyle(color: context.palette.textSoft))
            else if (_reviews.isEmpty)
              Text(
                'Henüz yorum yok. İlk yorumu sen yaz.',
                style: TextStyle(color: context.palette.textSoft),
              )
            else
              for (var i = 0; i < _reviews.length; i++)
                GroupedRow(
                  index: i,
                  count: _reviews.length,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListRow(
                        leading: PersonAvatar(
                          name: _reviews[i].displayName,
                          size: 40,
                        ),
                        title: _reviews[i].displayName,
                        subtitle: formatMatchDate(_reviews[i].createdAt),
                        trailing: _Stars(rating: _reviews[i].rating),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(left: 54),
                        child: Text(_reviews[i].body, style: text.bodyLarge),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label, this.color});

  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                height: 1.05,
                color: color ?? context.palette.text,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating});

  final int rating;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: '5 üzerinden $rating',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(
                i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 15,
                color: i <= rating ? palette.gold : palette.line,
              ),
          ],
        ),
      ),
    );
  }
}
