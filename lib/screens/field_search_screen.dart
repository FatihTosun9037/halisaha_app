import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/field_repository.dart';
import '../data/repository_exception.dart';
import '../data/list_page.dart';
import '../models/field_venue.dart';
import '../theme/app_theme.dart';
import 'field_detail_screen.dart';
import '../widgets/list_group.dart';
import '../widgets/pitch_badge.dart';
import '../widgets/async_body.dart';
import '../widgets/design_system.dart';
import '../widgets/nearby_pitch_rail.dart';
import '../widgets/empty_state.dart';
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

  Widget _fieldCard(FieldVenue field, int index) {
    final palette = context.palette;
    final fee = field.hourlyFee.trim();
    final hasFee = fee.isNotEmpty && RegExp(r'\d').hasMatch(fee);
    return GroupedRow(
      index: index,
      count: _page.items.length,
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
      child: ListRow(
        leading: const PitchBadge(size: 48),
        title: field.name,
        subtitle: field.location,
        caption: MetaLine(
          children: [
            RatingLabel(rating: field.rating),
            MetaText(
              field.isOpen ? 'Açık' : 'Kapalı',
              color: field.isOpen ? palette.turf : palette.danger,
            ),
          ],
        ),
        trailing: hasFee
            ? ValueBlock(value: fee, unit: 'saatlik')
            : const MetaText('Ücret yok'),
      ),
    );
  }

  Widget _registeredFields() {
    if (_page.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_page.error != null) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Sahalar açılamadı',
        message: _page.error!,
        action: FilledButton(
          onPressed: _reload,
          child: const Text('Yeniden dene'),
        ),
      );
    }
    if (_page.items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          'Kayıtlı saha henüz yok.',
          style: TextStyle(color: context.palette.muted),
        ),
      );
    }
    return Column(
      children: [
        for (var index = 0; index < _page.items.length; index++)
          _fieldCard(_page.items[index], index),
        if (_page.hasMore)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _page.loadingMore ? null : _loadMore,
              child: Text(_page.loadingMore ? 'Yükleniyor...' : 'Daha fazla saha'),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _queryController.text.trim();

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
        Expanded(
          child: query.isEmpty
              ? RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      const NearbyPitchRail(scrollable: false),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: SectionLabel('Kayıtlı sahalar'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _registeredFields(),
                      ),
                    ],
                  ),
                )
              : AsyncBody(
                  isLoading: _page.loading,
                  errorMessage: _page.error,
                  isEmpty: _page.items.isEmpty,
                  emptyIcon: Icons.stadium_outlined,
                  emptyWidget: const EmptyState(
                    icon: Icons.stadium_outlined,
                    title: 'Saha bulunamadı',
                    message: 'Aramanızla eşleşen saha yok. Farklı bir ad deneyin.',
                  ),
                  onRetry: _reload,
                  child: PagedListView(
                    motion: MotionKind.sweep,
                    itemCount: _page.items.length,
                    hasMore: _page.hasMore,
                    loadingMore: _page.loadingMore,
                    onRefresh: _reload,
                    onLoadMore: _loadMore,
                    itemBuilder: (context, index) {
                      return _fieldCard(_page.items[index], index);
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
