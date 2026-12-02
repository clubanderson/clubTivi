import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'time_format.dart';
import 'weather_service.dart';

class WeatherClockWidget extends ConsumerStatefulWidget {
  const WeatherClockWidget({super.key});

  @override
  ConsumerState<WeatherClockWidget> createState() => _WeatherClockWidgetState();
}

class _WeatherClockWidgetState extends ConsumerState<WeatherClockWidget> {
  late Timer _timer;
  // The time is formatted in build(), so it follows the 24-hour setting.

  @override
  void initState() {
    super.initState();
    _updateTime();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _updateTime());
  }

  void _updateTime() {
    setState(() {
      // Rebuild so build() reads the current time.
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weather = ref.watch(weatherProvider);
    final useF = ref.watch(weatherUseFahrenheitProvider);
    final use24 = ref.watch(use24HourTimeProvider);
    final timeText =
        DateFormat(use24 ? 'HH:mm' : 'h:mm a').format(DateTime.now());
    const style = TextStyle(color: Colors.white70, fontSize: 12);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (weather != null) ...[
            Text(
              '${weather.icon} ${useF ? (weather.tempC * 9 / 5 + 32).round() : weather.tempC.round()}°${useF ? "F" : "C"} ${weather.city}',
              style: style,
            ),
            const SizedBox(width: 8),
            Text('|', style: style.copyWith(color: Colors.white24)),
            const SizedBox(width: 8),
          ],
          Text(timeText, style: style),
        ],
      ),
    );
  }
}
