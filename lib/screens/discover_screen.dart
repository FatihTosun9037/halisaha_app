import 'package:flutter/material.dart';

import 'field_search_screen.dart';
import 'player_explore_screen.dart';

class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Halı Sahalar'),
              Tab(text: 'Oyuncular'),
            ],
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _KeptAlive(child: FieldSearchScreen()),
                _KeptAlive(child: PlayerExploreScreen()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeptAlive extends StatefulWidget {
  const _KeptAlive({required this.child});

  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
