import 'dart:async';

import 'package:flutter/material.dart';

import '../data/list_page.dart';
import '../data/profile_repository.dart';
import '../data/repository_exception.dart';
import '../models/player_profile.dart';
import '../widgets/player_position_field.dart';
import '../models/rateable_match.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../widgets/app_card.dart';
import '../widgets/async_body.dart';
import '../widgets/design_system.dart';
import '../widgets/empty_state.dart';
import '../widgets/paged_list_view.dart';
import '../widgets/rise_in.dart';

class PlayerExploreScreen extends StatefulWidget {
  const PlayerExploreScreen({
    super.key,
    this.repository,
    this.initialPosition = '',
    this.memberIds = const {},
    this.onAdd,
  });

  final ProfileRepository? repository;
  final String initialPosition;
  final Set<String> memberIds;
  final Future<void> Function(PlayerProfile player)? onAdd;

  @override
  State<PlayerExploreScreen> createState() => _PlayerExploreScreenState();
}

class _PlayerExploreScreenState extends State<PlayerExploreScreen> {
  late final ProfileRepository _repository;
  final _locationController = TextEditingController();
  String _positionFilter = '';
  var _page = PagedSnapshot<PlayerProfile>.initial();
  String? _ratingPlayerId;
  String? _addingPlayerId;
  bool? _discoverable;
  var _savingDiscoverable = false;
  late final Set<String> _memberIds;
  Timer? _debounce;
  String _appliedPosition = '';
  String _appliedLocation = '';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ProfileRepository();
    _positionFilter = widget.initialPosition;
    _appliedPosition = widget.initialPosition;
    _memberIds = {...widget.memberIds};
    _locationController.addListener(_scheduleFilter);
    _reload();
    _loadDiscoverable();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _loadDiscoverable() async {
    try {
      final me = await _repository.fetchCurrent();
      if (!mounted || me == null) return;
      setState(() => _discoverable = me.isDiscoverable);
    } catch (_) {}
  }

  Future<void> _setDiscoverable(bool value) async {
    final previous = _discoverable;
    setState(() {
      _discoverable = value;
      _savingDiscoverable = true;
    });
    try {
      await _repository.setDiscoverable(value);
    } catch (error) {
      if (!mounted) return;
      setState(() => _discoverable = previous);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _savingDiscoverable = false);
    }
  }

  Future<void> _addPlayer(PlayerProfile player) async {
    final onAdd = widget.onAdd;
    if (onAdd == null || _addingPlayerId != null) return;
    setState(() => _addingPlayerId = player.id);
    try {
      await onAdd(player);
      if (!mounted) return;
      setState(() => _memberIds.add(player.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${player.displayName} kadroya eklendi.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _addingPlayerId = null);
    }
  }

  void _scheduleFilter() {
    if (_positionFilter == _appliedPosition &&
        _locationController.text == _appliedLocation) {
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _reload();
    });
  }

  Future<void> _reload() async {
    final position = _positionFilter;
    final location = _locationController.text;
    final filterChanged =
        position != _appliedPosition || location != _appliedLocation;
    _appliedPosition = position;
    _appliedLocation = location;
    final next = PagedSnapshot<PlayerProfile>(
      items: filterChanged ? <PlayerProfile>[] : _page.items,
      hasMore: filterChanged ? false : _page.hasMore,
      generation: _page.generation,
    ).startReload();
    final generation = next.generation;
    setState(() => _page = next);
    try {
      final players = await _repository.listPlayers(
        position: position,
        location: location,
      );
      if (!mounted || _page.generation != generation) return;
      setState(() => _page = next.replace(players));
    } catch (error) {
      if (!mounted || _page.generation != generation) return;
      _showFailure(next, userVisibleError(error), more: false);
    }
  }

  Future<void> _loadMore() async {
    if (!_page.canLoadMore) return;
    final next = _page.startLoadMore();
    final generation = next.generation;
    final position = _positionFilter;
    final location = _locationController.text;
    setState(() => _page = next);
    try {
      final players = await _repository.listPlayers(
        offset: next.items.length,
        position: position,
        location: location,
      );
      if (!mounted || _page.generation != generation) return;
      setState(() => _page = next.append(players));
    } catch (error) {
      if (!mounted || _page.generation != generation) return;
      _showFailure(next, userVisibleError(error), more: true);
    }
  }

  void _showFailure(
    PagedSnapshot<PlayerProfile> next,
    String message, {
    required bool more,
  }) {
    final failed = next.fail(message, more: more);
    setState(() => _page = failed);
    if (failed.items.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _ratePlayer(PlayerProfile player) async {
    if (_ratingPlayerId != null) return;
    setState(() => _ratingPlayerId = player.id);

    try {
      final matches = await _repository.listRateableMatches(player.id);
      if (!mounted) return;
      if (matches.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Puan vermek için birlikte oynadığınız geçmiş bir maç olmalı.',
            ),
          ),
        );
        return;
      }

      final selectedMatch = await showModalBottomSheet<RateableMatch>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.palette.surface,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${player.displayName} için maç seç',
                  style: TextStyle(
                    color: context.palette.text,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: matches.length,
                    separatorBuilder: (_, _) =>
                        Divider(color: context.palette.line, height: 1),
                    itemBuilder: (context, index) {
                      final match = matches[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(match.title),
                        subtitle: Text(
                          match.existingRating == null
                              ? formatMatchDate(match.startsAt)
                              : '${formatMatchDate(match.startsAt)} • Mevcut puanın: ${match.existingRating}/5',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(sheetContext).pop(match),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (selectedMatch == null || !mounted) return;

      final rating = await _chooseRating(player, selectedMatch);
      if (rating == null || !mounted) return;
      await _repository.submitPlayerRating(
        matchId: selectedMatch.matchId,
        playerId: player.id,
        rating: rating,
      );
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Oyuncu puanı kaydedildi.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
      }
    } finally {
      if (mounted) setState(() => _ratingPlayerId = null);
    }
  }

  Future<int?> _chooseRating(PlayerProfile player, RateableMatch match) async {
    var selectedRating = match.existingRating ?? 0;
    return showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('${player.displayName} puanı'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(match.title),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (index) {
                  final value = index + 1;
                  return IconButton(
                    tooltip: '$value yıldız',
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    onPressed: () => setDialogState(() {
                      selectedRating = value;
                    }),
                    icon: Icon(
                      selectedRating >= value ? Icons.star : Icons.star_outline,
                      color: Colors.amber,
                    ),
                  );
                }),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: selectedRating == 0
                  ? null
                  : () => Navigator.of(dialogContext).pop(selectedRating),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtering =
        _positionFilter.isNotEmpty ||
        _locationController.text.trim().isNotEmpty;
    return Column(
      children: [
        if (_discoverable != null)
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            title: const Text('Beni bulabilsinler'),
            subtitle: const Text(
              'Açıkken organizatörler boş pozisyon için seni arayabilir.',
            ),
            value: _discoverable!,
            onChanged: _savingDiscoverable ? null : _setDiscoverable,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: PlayerPositionField(
                  value: _positionFilter.isEmpty ? null : _positionFilter,
                  emptyLabel: 'Tümü',
                  label: 'Mevki',
                  onChanged: (value) {
                    setState(() => _positionFilter = value ?? '');
                    _scheduleFilter();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _locationController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.place_outlined),
                    hintText: 'Konum',
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AsyncBody(
            isLoading: _page.loading,
            errorMessage: _page.error,
            isEmpty: _page.items.isEmpty,
            emptyWidget: EmptyState(
              icon: Icons.groups_outlined,
              title: filtering ? 'Oyuncu bulunamadı' : 'Takım için oyuncu yok',
              message: filtering
                  ? 'Bu süzgeçe uyan, aramada görünen oyuncu yok.'
                  : 'Aramada görünen oyuncu yok. Anahtarı açarak kendini bulunabilir yapabilirsin.',
            ),
            onRetry: _reload,
            child: PagedListView(
              motion: MotionKind.pop,
              itemCount: _page.items.length,
              hasMore: _page.hasMore,
              loadingMore: _page.loadingMore,
              onRefresh: _reload,
              onLoadMore: _loadMore,
              itemBuilder: (context, index) {
                final player = _page.items[index];
                final isMe = player.id == _repository.currentUserId;
                final initial = player.displayName.isEmpty
                    ? '?'
                    : player.displayName.substring(0, 1).toUpperCase();
                final facts = player.visibleFacts;

                final text = Theme.of(context).textTheme;
                return AppCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: context.palette.mintDeep,
                        backgroundImage: player.avatarUrl == null
                            ? null
                            : NetworkImage(player.avatarUrl!),
                        child: player.avatarUrl == null
                            ? Text(
                                initial,
                                style: TextStyle(
                                  color: context.palette.onDeep,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(player.displayName, style: text.titleMedium),
                            if (facts.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(facts.join(' · '), style: text.bodyMedium),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      widget.onAdd != null
                        ? _addingPlayerId == player.id
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : FilledButton(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                  ),
                                  onPressed:
                                      _memberIds.contains(player.id) ||
                                          _addingPlayerId != null
                                      ? null
                                      : () => _addPlayer(player),
                                  child: Text(
                                    _memberIds.contains(player.id)
                                        ? 'Kadroda'
                                        : 'Ekle',
                                  ),
                                )
                        : isMe
                        ? const StatusBadge(
                            label: 'Sen',
                            tone: StatusTone.positive,
                          )
                        : IconButton(
                            tooltip: 'Oyuncuyu puanla',
                            onPressed: _ratingPlayerId == null
                                ? () => _ratePlayer(player)
                                : null,
                            icon: _ratingPlayerId == player.id
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.star_outline),
                          ),
                    ],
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
