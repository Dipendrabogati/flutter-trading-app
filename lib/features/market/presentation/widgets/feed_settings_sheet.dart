import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../application/feed_controller.dart';
import '../../domain/stock.dart';

/// Debug controls for the mock feed: tick rate presets, a fine-grained
/// slider and pause/resume.
class FeedSettingsSheet extends StatelessWidget {
  const FeedSettingsSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const FeedSettingsSheet(),
  );

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedController>();
    final theme = Theme.of(context);
    final rate = feed.ticksPerSecondPerStock;
    final overall = rate * kStocks.length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Market feed (debug)', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '${_fmt(rate)} ticks/sec per stock · '
              '${_fmt(overall)} ticks/sec overall',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in FeedController.presets.entries)
                  ChoiceChip(
                    label: Text('${entry.key} (${_fmt(entry.value)})'),
                    selected: rate == entry.value,
                    onSelected: (_) =>
                        feed.ticksPerSecondPerStock = entry.value,
                  ),
              ],
            ),
            Slider(
              value: rate,
              min: feed.minRate,
              max: feed.maxRate,
              divisions: ((feed.maxRate - feed.minRate) * 5).round(),
              label: _fmt(rate),
              onChanged: (v) => feed.ticksPerSecondPerStock = v,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Feed running'),
              value: !feed.isPausedByUser,
              onChanged: (_) => feed.togglePause(),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
