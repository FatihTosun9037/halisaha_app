import 'dart:async';

import 'package:flutter/material.dart';

import '../data/field_repository.dart';
import '../data/repository_exception.dart';
import '../data/list_page.dart';
import '../models/field_venue.dart';
import '../theme/app_theme.dart';
import 'field_detail_screen.dart';
import '../widgets/app_card.dart';
import '../widgets/async_body.dart';
import '../widgets/nearby_pitch_rail.dart';
import '../widgets/paged_list_view.dart';
import '../widgets/rise_in.dart';

class FieldSearchScreen extends StatefulWidget {
  const FieldSearchScreen({super.key, this.repository});

  final FieldRepository? repository;

  @override
  State<FieldSearchScreen> createState() => _FieldSearchScreenState();
}

class _FieldSearchScreenState extends State<FieldSearchScreen> {
  late final FieldRepository _repository;
  final _queryController = TextEditingController();
  var _page = PagedSnapshot<FieldVenue>.initial();
  Timer? _debounce;
  String _appliedQuery = '';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? FieldRepository();
    _queryController.addListener(_scheduleSearch);
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  void _scheduleSearch() {
    if (_queryController.text == _appliedQuery) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _reload();
    });
  }

  Future<void> _reload() async {
    final query = _queryController.text;
    final queryChanged = query != _appliedQuery;
    _appliedQuery = query;
    final next = PagedSnapshot<FieldVenue>(
      items: queryChanged ? <FieldVenue>[] : _page.items,
      hasMore: queryChanged ? false : _page.hasMore,
      generation: _page.generation,
    ).startReload();
    final generation = next.generation;
    setState(() => _page = next);
    try {
      final fields = await _repository.listFields(query: query);
      if (!mounted || _page.generation != generation) return;
      setState(() => _page = next.replace(fields));
    } catch (error) {
      if (!mounted || _page.generation != generation) return;
      _showFailure(next, userVisibleError(error), more: false);
    }
  }

  Future<void> _loadMore() async {
    if (!_page.canLoadMore) return;
    final next = _page.startLoadMore();
    final generation = next.generation;
    final query = _queryController.text;
    setState(() => _page = next);
    try {
      final fields = await _repository.listFields(
        offset: next.items.length,
        query: query,
      );
      if (!mounted || _page.generation != generation) return;
      setState(() => _page = next.append(fields));
    } catch (error) {
      if (!mounted || _page.generation != generation) return;
      _showFailure(next, userVisibleError(error), more: true);
    }
  }

  void _showFailure(
    PagedSnapshot<FieldVenue> next,
    String message, {
    required bool more,
  }) {
    final failed = next.fail(message, more: more);
    setState(() => _page = failed);
    if (failed.items.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final query = _queryController.text.trim();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _queryController,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Saha veya kampüs ara',
            ),
          ),
        ),
        if (query.isEmpty) const NearbyPitchRail(),
        Expanded(
          child: AsyncBody(
            isLoading: _page.loading,
            errorMessage: _page.error,
            isEmpty: _page.items.isEmpty,
            emptyIcon: Icons.stadium_outlined,
            emptyMessage: query.isEmpty
                ? 'Henüz saha kaydı yok.'
                : 'Aramanızla eşleşen saha yok.',
            onRetry: _reload,
            child: PagedListView(
              motion: MotionKind.sweep,
              itemCount: _page.items.length,
              hasMore: _page.hasMore,
              loadingMore: _page.loadingMore,
              onRefresh: _reload,
              onLoadMore: _loadMore,
              itemBuilder: (context, index) {
                final field = _page.items[index];
                return AppCard(
                  onTap: () async {
                    final updated = await Navigator.of(context).push<FieldVenue>(
                      MaterialPageRoute(
                        builder: (_) => FieldDetailScreen(field: field),
                      ),
                    );
                    if (updated == null || !mounted) return;
                    setState(() {
                      final items = [..._page.items];
                      items[index] = updated;
                      _page = PagedSnapshot(
                        items: items,
                        hasMore: _page.hasMore,
                        generation: _page.generation,
                      );
                    });
                  },
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: context.palette.mintDeep,
                      child: Icon(Icons.stadium, color: context.palette.onDeep),
                    ),
                    title: Text(field.name, style: text.titleMedium),
                    subtitle: Text(
                      '${field.location}\nPuan: ${field.rating}  •  ${field.hourlyFee}/saat',
                      style: text.bodyMedium,
                    ),
                    isThreeLine: true,
                    trailing: Icon(
                      field.isOpen ? Icons.check_circle : Icons.cancel,
                      color: field.isOpen ? context.palette.mint : scheme.error,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
