import 'package:flutter/material.dart';

import '../data/list_page.dart';
import '../data/repository_exception.dart';
import '../data/match_repository.dart';
import '../models/match_listing.dart';
import '../widgets/async_body.dart';
import '../widgets/match_card.dart';
import '../widgets/paged_list_view.dart';
import '../widgets/rise_in.dart';
import 'create_match_screen.dart';
import 'match_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.repository});

  final MatchRepository? repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final MatchRepository _repository;
  var _page = PagedSnapshot<MatchListing>.initial();
  String? _busyMatchId;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MatchRepository();
    _reload();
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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createMatch() async {
    final created = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const CreateMatchScreen()));
    if (created == true) {
      await _reload();
    }
  }

  Future<void> _join(MatchListing match) async {
    setState(() => _busyMatchId = match.id);
    try {
      await _repository.joinMatch(match.id);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _busyMatchId = null);
    }
  }

  Future<void> _leave(MatchListing match) async {
    setState(() => _busyMatchId = match.id);
    try {
      await _repository.leaveMatch(match.id);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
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
    if (match.organizerId != _repository.currentUserId) {
      return;
    }

    setState(() => _busyMatchId = match.id);
    try {
      await _repository.deleteMatch(match.id);
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('İlan silindi.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _busyMatchId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: BounceIn(
        child: FloatingActionButton.extended(
          onPressed: _createMatch,
          icon: const Icon(Icons.add),
          label: const Text('Etkinlik oluştur'),
        ),
      ),
      body: AsyncBody(
        isLoading: _page.loading,
        errorMessage: _page.error,
        isEmpty: _page.items.isEmpty,
        emptyMessage: 'Henüz maç ilanı yok. İlk ilanı sen oluştur.',
        emptyIcon: Icons.sports_soccer_outlined,
        onRetry: _reload,
        child: PagedListView(
          itemCount: _page.items.length,
          hasMore: _page.hasMore,
          loadingMore: _page.loadingMore,
          onRefresh: _reload,
          onLoadMore: _loadMore,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          itemBuilder: (context, index) {
            final match = _page.items[index];
            return MatchCard(
              match: match,
              currentUserId: _repository.currentUserId,
              busy: _busyMatchId == match.id,
              onJoin: () => _join(match),
              onLeave: () => _leave(match),
              onDelete: () => _deleteMatch(match),
              onTap: () => _openDetail(match),
            );
          },
        ),
      ),
    );
  }
}
