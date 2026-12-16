import 'package:material_ui/material_ui.dart';

import '../data/list_page.dart';
import '../data/repository_exception.dart';
import '../data/match_repository.dart';
import '../models/match_listing.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../utils/text_fold.dart';
import '../widgets/async_body.dart';
import '../widgets/design_system.dart';
import '../widgets/empty_state.dart';
import '../widgets/goal_celebration.dart';
import '../widgets/match_card.dart';
import '../widgets/paged_list_view.dart';
import 'create_match_screen.dart';
import 'match_detail_screen.dart';

enum _ReservationSort { soonest, spots }

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.repository,
    this.refreshToken = 0,
    this.calendarToken = 0,
    this.onChanged,
  });

  final MatchRepository? repository;
  final int refreshToken;
  final int calendarToken;
  final VoidCallback? onChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final MatchRepository _repository;
  final _searchController = TextEditingController();
  var _page = PagedSnapshot<MatchListing>.initial();
  String? _busyMatchId;
  var _calendar = false;
  var _sort = _ReservationSort.soonest;
  late int _seenCalendarToken;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MatchRepository();
    _seenCalendarToken = widget.calendarToken;
    _calendar = widget.calendarToken > 0;
    _searchController.addListener(() => setState(() {}));
    _reload();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) _reload();
    if (widget.calendarToken != _seenCalendarToken) {
      _seenCalendarToken = widget.calendarToken;
      _calendar = true;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MatchListing> get _visible {
    final query = foldForSearch(_searchController.text.trim());
    final items = [..._page.items];
    if (query.isNotEmpty) {
      items.retainWhere((match) {
        return foldForSearch(match.title).contains(query) ||
            foldForSearch(match.location).contains(query);
      });
    }
    if (_calendar || _sort == _ReservationSort.soonest) {
      items.sort((a, b) => a.startsAt.compareTo(b.startsAt));
    } else {
      items.sort((a, b) => b.spotsLeft.compareTo(a.spotsLeft));
    }
    return items;
  }

  Future<void> _reload() async {
    final next = _page.startReload();
    final generation = next.generation;
    setState(() => _page = next);
    try {
      final matches = await _repository.listOpenMatches();
      if (!mounted || _page.generation != generation) return;
      setState(() => _page = next.replace(matches));
    } catch (error) {
      if (!mounted || _page.generation != generation) return;
      _showFailure(next, userVisibleError(error), more: false);
    }
  }

  Future<void> _loadMore() async {
    if (!_page.canLoadMore) return;
    final next = _page.startLoadMore();
    final generation = next.generation;
    setState(() => _page = next);
    try {
      final matches = await _repository.listOpenMatches(
        offset: next.items.length,
      );
      if (!mounted || _page.generation != generation) return;
      setState(() => _page = next.append(matches));
    } catch (error) {
      if (!mounted || _page.generation != generation) return;
      _showFailure(next, userVisibleError(error), more: true);
    }
  }

  void _showFailure(
    PagedSnapshot<MatchListing> next,
    String message, {
    required bool more,
  }) {
    final failed = next.fail(message, more: more);
    setState(() => _page = failed);
    if (failed.items.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createMatch() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreateMatchScreen()),
    );
    if (created == true && mounted) {
      showGoalCelebration(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rezervasyon kaydedildi.')),
      );
      widget.onChanged?.call();
      await _reload();
    }
  }

  Future<void> _join(MatchListing match) async {
    setState(() => _busyMatchId = match.id);
    try {
      await _repository.joinMatch(match.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maça katıldın.')),
      );
      widget.onChanged?.call();
      await _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userVisibleError(error))),
      );
    } finally {
      if (mounted) setState(() => _busyMatchId = null);
    }
  }

  Future<void> _leave(MatchListing match) async {
    final confirmed = await confirmAction(
      context,
      title: 'Maçtan ayrıl',
      message: 'Bu rezervasyondaki yerin kapanır.',
      confirmLabel: 'Ayrıl',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busyMatchId = match.id);
    try {
      await _repository.leaveMatch(match.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maçtan ayrıldın.')),
      );
      widget.onChanged?.call();
      await _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userVisibleError(error))),
      );
    } finally {
      if (mounted) setState(() => _busyMatchId = null);
    }
  }

  Future<void> _openDetail(MatchListing match) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => MatchDetailScreen(match: match)),
    );
    if (mounted) await _reload();
  }

  Future<void> _deleteMatch(MatchListing match) async {
    if (match.organizerId != _repository.currentUserId) return;

    final confirmed = await confirmAction(
      context,
      title: 'Rezervasyonu sil',
      message: 'Bu rezervasyon kalıcı olarak silinir.',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busyMatchId = match.id);
    try {
      await _repository.deleteMatch(match.id);
      widget.onChanged?.call();
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rezervasyon silindi.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userVisibleError(error))),
      );
    } finally {
      if (mounted) setState(() => _busyMatchId = null);
    }
  }

  bool _newDay(List<MatchListing> items, int index) {
    if (!_calendar || index == 0) return _calendar && index == 0;
    final previous = items[index - 1].startsAt;
    final current = items[index].startsAt;
    return previous.year != current.year ||
        previous.month != current.month ||
        previous.day != current.day;
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final searching = _searchController.text.trim().isNotEmpty;
    final wide = MediaQuery.sizeOf(context).width >= wideLayoutBreakpoint;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createMatch,
        icon: const Icon(Icons.add),
        label: const Text('Yeni rezervasyon'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Maç veya saha ara',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('Liste')),
                          ButtonSegment(value: true, label: Text('Takvim')),
                        ],
                        selected: {_calendar},
                        onSelectionChanged: (value) {
                          setState(() => _calendar = value.first);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<_ReservationSort>(
                      tooltip: 'Sırala',
                      initialValue: _sort,
                      onSelected: (value) => setState(() => _sort = value),
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: _ReservationSort.soonest,
                          child: Text('Yakın tarih'),
                        ),
                        PopupMenuItem(
                          value: _ReservationSort.spots,
                          child: Text('Boş yer'),
                        ),
                      ],
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        child: Icon(Icons.swap_vert_rounded),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (wide && visible.isNotEmpty)
            // Sütunlar MatchCard'ın geniş düzeniyle hizalıdır.
            Padding(
              padding: const EdgeInsets.fromLTRB(35, 4, 35, 6),
              child: DefaultTextStyle(
                style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: context.palette.muted,
                ),
                child: const Row(
                  children: [
                    SizedBox(width: 109, child: Text('Başlama')),
                    Expanded(flex: 3, child: Text('Maç')),
                    SizedBox(width: 12),
                    Expanded(flex: 2, child: Text('Saha')),
                    SizedBox(width: 12),
                    SizedBox(width: 140, child: Text('Kadro')),
                    SizedBox(width: 220),
                  ],
                ),
              ),
            ),
          Expanded(
            child: AsyncBody(
              isLoading: _page.loading,
              errorMessage: _page.error,
              isEmpty: _page.items.isEmpty,
              emptyIcon: Icons.event_available_outlined,
              emptyWidget: EmptyState(
                icon: Icons.event_available_outlined,
                title: 'Henüz rezervasyon yok',
                message: 'İlk maçı planlayarak saha ve saati ayır.',
                action: FilledButton.icon(
                  onPressed: _createMatch,
                  icon: const Icon(Icons.add),
                  label: const Text('Yeni rezervasyon'),
                ),
              ),
              onRetry: _reload,
              child: visible.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Sonuç yok',
                      message: searching
                          ? 'Bu aramayla eşleşen rezervasyon yok.'
                          : 'Gösterilecek rezervasyon yok.',
                      action: _page.hasMore
                          ? TextButton(
                              onPressed: _loadMore,
                              child: const Text('Daha fazla yükle'),
                            )
                          : null,
                    )
                  : PagedListView(
                      itemCount: visible.length,
                      hasMore: _page.hasMore,
                      loadingMore: _page.loadingMore,
                      onRefresh: _reload,
                      onLoadMore: _loadMore,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemBuilder: (context, index) {
                        final match = visible[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_newDay(visible, index))
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: SectionLabel(
                                  formatMatchDay(match.startsAt),
                                ),
                              ),
                            MatchCard(
                              match: match,
                              currentUserId: _repository.currentUserId,
                              busy: _busyMatchId == match.id,
                              wide: wide,
                              onJoin: () => _join(match),
                              onLeave: () => _leave(match),
                              onDelete: () => _deleteMatch(match),
                              onTap: () => _openDetail(match),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
