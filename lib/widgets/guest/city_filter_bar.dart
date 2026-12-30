// lib/widgets/guest/city_filter_bar.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/pg_model.dart';
import '../../utils/constants.dart';

const String kAllCities = 'All';

/// Cities that have at least one PG, busiest first. Spelling differences in
/// letter case are treated as the same city.
List<String> citiesOf(List<PgModel> pgs) {
  final names = <String, String>{};
  final counts = <String, int>{};
  for (final pg in pgs) {
    final city = pg.city.trim();
    if (city.isEmpty) continue;
    final key = city.toLowerCase();
    names.putIfAbsent(key, () => city);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  final keys = names.keys.toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return [for (final k in keys) names[k]!];
}

bool pgInCity(PgModel pg, String city) =>
    city == kAllCities || pg.city.trim().toLowerCase() == city.toLowerCase();

/// Horizontally scrolling city chips: All, Phagwara, Delhi…
/// Takes no space when no PG has a city yet.
class CityFilterBar extends StatelessWidget {
  final List<String> cities;
  final String selected;
  final ValueChanged<String> onSelected;
  final EdgeInsets padding;

  const CityFilterBar({
    super.key,
    required this.cities,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    if (cities.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: padding,
      child: Row(
        children: [
          Icon(Icons.location_city_rounded, size: 18, color: Colors.white.withOpacity(0.45)),
          const SizedBox(width: 10),
          for (final city in [kAllCities, ...cities])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(city == kAllCities ? 'All cities' : city),
                selected: selected.toLowerCase() == city.toLowerCase(),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selectedColor: kLivinkeyGreen,
                backgroundColor: const Color(0xFF161616),
                side: BorderSide(
                  color: selected.toLowerCase() == city.toLowerCase()
                      ? kLivinkeyGreen
                      : Colors.white.withOpacity(0.12),
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                labelStyle: TextStyle(
                  color: selected.toLowerCase() == city.toLowerCase()
                      ? Colors.black
                      : Colors.white.withOpacity(0.7),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  onSelected(city);
                },
              ),
            ),
        ],
      ),
    );
  }
}
