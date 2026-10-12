import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/utils/nearby.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Thin strip shown above a listing feed explaining that results are limited to
/// [Nearby.radiusKm] around the user's chosen location, with a shortcut to
/// change it. Renders nothing until a location is set.
class NearbyBar extends StatelessWidget {
  const NearbyBar({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = Provider.of<UserLocationProvider>(context).location;
    if (loc == null) return const SizedBox.shrink();

    final lang = Provider.of<LanguageProvider>(context);
    final label = loc.address.trim();
    final km = Nearby.radiusKm.toStringAsFixed(0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Material(
        color: const Color(0xFF2563EB).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showLocationSelector(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.my_location, size: 16, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${lang.trWith('within_km', {'km': km})}'
                    '${label.isNotEmpty ? ' · $label' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  lang.tr('change_location'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF2563EB),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Icon(Icons.chevron_right, size: 16, color: Color(0xFF2563EB)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
