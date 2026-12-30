// Responsive PG listing shared by the guest Home and Search screens.
import 'package:flutter/material.dart';

import '../../models/pg_model.dart';
import 'pg_card.dart';

/// A grid of PG cards whose rows are as tall as their content, so a card with
/// an offer can never overflow. The number of columns follows the width.
class PgList extends StatelessWidget {
  final List<PgModel> pgs;
  final ValueChanged<PgModel> onTap;
  final bool compact;

  const PgList({
    super.key,
    required this.pgs,
    required this.onTap,
    this.compact = false,
  });

  static const double _gap = 12;
  static const double _minCardWidth = 145;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + _gap) / (_minCardWidth + _gap))
            .floor()
            .clamp(1, 5)
            .toInt();
        return ListView.separated(
          physics: compact
              ? const ClampingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                )
              : const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
          padding: const EdgeInsets.only(bottom: 12),
          itemCount: (pgs.length / columns).ceil(),
          separatorBuilder: (_, __) => const SizedBox(height: _gap),
          itemBuilder: (context, row) {
            final first = row * columns;
            // Cards in one row share the height of the tallest one.
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: first + i < pgs.length
                          ? _card(first + i)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _card(int index) {
    final pg = pgs[index];
    return TweenAnimationBuilder<double>(
      key: ValueKey(pg.id),
      duration: Duration(milliseconds: 300 + (index.clamp(0, 8).toInt() * 40)),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: child,
        ),
      ),
      child: PgCard(pg: pg, onTap: () => onTap(pg)),
    );
  }
}

/// Header above a list. On normal phones the header stays in place; on short
/// screens (small phones, landscape) it scrolls away so the list has room.
class CollapsingHeaderBody extends StatelessWidget {
  final bool compact;
  final List<Widget> header;
  final Widget content;

  const CollapsingHeaderBody({
    super.key,
    required this.compact,
    required this.header,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    final head = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: header,
    );
    if (!compact) {
      return Column(
        children: [
          head,
          Expanded(child: content),
        ],
      );
    }
    return NestedScrollView(
      headerSliverBuilder: (_, __) => [SliverToBoxAdapter(child: head)],
      body: content,
    );
  }
}
