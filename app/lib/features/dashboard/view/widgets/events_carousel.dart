import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_widgets.dart';

/// A community health event shown on the Today tab.
class HealthEvent {
  const HealthEvent({
    required this.title,
    required this.startsAt,
    required this.place,
    required this.icon,
  });

  final String title;
  final DateTime startsAt;
  final String place;
  final IconData icon;

  /// Sample events, always a few days ahead of [today], so the carousel can
  /// be shown without a server. Marked "Sample event" on screen.
  static List<HealthEvent> samples(DateTime today) {
    DateTime at(int days, int hour) => DateTime(today.year, today.month, today.day + days, hour);
    return [
      HealthEvent(
        title: 'Blood donation drive',
        startsAt: at(3, 9),
        place: 'Community hall',
        icon: Icons.bloodtype_rounded,
      ),
      HealthEvent(
        title: 'Health talk: Dental care',
        startsAt: at(7, 14),
        place: 'Public library',
        icon: Icons.record_voice_over_rounded,
      ),
      HealthEvent(
        title: 'Community health check',
        startsAt: at(12, 10),
        place: 'Community centre',
        icon: Icons.monitor_heart_rounded,
      ),
    ];
  }
}

/// "Upcoming events": one event at a time, sliding on by itself every few
/// seconds (not with reduced motion), with arrows and dots to move by hand.
class EventsCarousel extends StatefulWidget {
  const EventsCarousel({super.key, required this.events, this.interval = const Duration(seconds: 5)});

  final List<HealthEvent> events;
  final Duration interval;

  @override
  State<EventsCarousel> createState() => _EventsCarouselState();
}

class _EventsCarouselState extends State<EventsCarousel> {
  final _pages = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    if (context.reduceMotion || widget.events.length < 2) return;
    _timer = Timer.periodic(widget.interval, (_) => _go(_index + 1));
  }

  void _go(int index) {
    if (!_pages.hasClients) return;
    final n = widget.events.length;
    final target = (index % n + n) % n;
    if (context.reduceMotion) {
      _pages.jumpToPage(target);
    } else {
      _pages.animateToPage(target,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final events = widget.events;

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: PageView.builder(
              controller: _pages,
              itemCount: events.length,
              onPageChanged: (i) {
                setState(() => _index = i);
                _restartTimer(); // a swipe by hand resets the timer
              },
              itemBuilder: (context, i) {
                final e = events[i];
                return Semantics(
                  label: 'Event ${i + 1} of ${events.length}',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(gradient: c.heroGradient),
                          child: Stack(
                            children: [
                              Center(child: Icon(e.icon, size: 64, color: Colors.white)),
                              Positioned(
                                left: AppSpace.md,
                                top: AppSpace.md,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpace.sm, vertical: 3),
                                  decoration: const BoxDecoration(
                                    color: Color(0x66000000),
                                    borderRadius:
                                        BorderRadius.all(Radius.circular(AppRadius.full)),
                                  ),
                                  child: Text('Sample event',
                                      style: text.labelMedium?.copyWith(
                                          color: Colors.white, fontSize: 12)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.title,
                                style: text.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 2),
                            Text(
                              '${DateFormat('EEE, d MMM · h:mm a').format(e.startsAt)} · ${e.place}',
                              style: text.bodyMedium?.tabular,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          _PagerControls(
            count: events.length,
            index: _index,
            onPrevious: () => _go(_index - 1),
            onNext: () => _go(_index + 1),
            previousLabel: 'Previous event',
            nextLabel: 'Next event',
          ),
        ],
      ),
    );
  }
}

/// Health and app tips with a title such as "Today's tip" or "Did you know?".
class HealthTip {
  const HealthTip(this.title, this.body, this.icon);

  final String title;
  final String body;
  final IconData icon;

  static const all = [
    HealthTip('Today’s tip',
        'Add a photo of the label when you save a medication. It will appear on your next dose card.',
        Icons.lightbulb_outline_rounded),
    HealthTip('Did you know?',
        'History shows your last 7 days alongside your last 30 days. Open it to compare the two.',
        Icons.insights_rounded),
    HealthTip('Health tip',
        'Keep medicines in a cool, dry place, away from sunlight and out of children’s reach.',
        Icons.health_and_safety_outlined),
    HealthTip('Did you know?',
        'You can filter Nearby by “Open 24 hours” to find places that stay open overnight.',
        Icons.near_me_outlined),
    HealthTip('Today’s tip',
        'Need to adjust a reminder? Open Medications, tap a medication, then tap the time to change it.',
        Icons.schedule_rounded),
    HealthTip('Health tip',
        'Missed a dose? Don’t take two at once to catch up unless your doctor or pharmacist says so.',
        Icons.medication_outlined),
  ];
}

/// One tip at a time; arrows and dots move between them. Starts on a
/// different tip each day.
class TipsCard extends StatefulWidget {
  const TipsCard({super.key, required this.day, this.tips = HealthTip.all});

  final DateTime day;
  final List<HealthTip> tips;

  @override
  State<TipsCard> createState() => _TipsCardState();
}

class _TipsCardState extends State<TipsCard> {
  late int _index =
      widget.day.difference(DateTime(widget.day.year)).inDays % widget.tips.length;

  void _go(int i) {
    final n = widget.tips.length;
    setState(() => _index = (i % n + n) % n);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final tip = widget.tips[_index];

    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.xs, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: context.motion(const Duration(milliseconds: 200)),
            child: Column(
              key: ValueKey(_index),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                      child: Icon(tip.icon, size: 18, color: c.accent),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Text(tip.title, style: text.titleSmall?.copyWith(color: c.accent)),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.md),
                  child: Text(tip.body, style: text.bodyMedium),
                ),
              ],
            ),
          ),
          _PagerControls(
            count: widget.tips.length,
            index: _index,
            onPrevious: () => _go(_index - 1),
            onNext: () => _go(_index + 1),
            previousLabel: 'Previous tip',
            nextLabel: 'Next tip',
          ),
        ],
      ),
    );
  }
}

class _PagerControls extends StatelessWidget {
  const _PagerControls({
    required this.count,
    required this.index,
    required this.onPrevious,
    required this.onNext,
    required this.previousLabel,
    required this.nextLabel,
  });

  final int count;
  final int index;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final String previousLabel;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: onPrevious,
          tooltip: previousLabel,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Semantics(
          label: '${index + 1} of $count',
          child: Row(
            children: [
              for (var i = 0; i < count; i++)
                AnimatedContainer(
                  duration: context.motion(const Duration(milliseconds: 200)),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == index ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == index ? c.accent : c.divider,
                    borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
                  ),
                ),
            ],
          ),
        ),
        IconButton(
          onPressed: onNext,
          tooltip: nextLabel,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}
