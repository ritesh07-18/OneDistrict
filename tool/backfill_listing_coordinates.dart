// One-off backfill: give old listings map coordinates by geocoding their
// free-text `location` with Mapbox, so "Get directions" can drop a real pin.
//
// Listings without coordinates still get directions via an address search
// (MapLinks.openDirectionsTo), so this is optional — it only upgrades them to
// a precise pin. It needs a service-role key because it writes rows it does
// not own.
//
// Usage (PowerShell):
//   $env:SUPABASE_URL="https://<ref>.supabase.co"
//   $env:SUPABASE_SERVICE_ROLE_KEY="<service-role-key>"
//   $env:MAPBOX_ACCESS_TOKEN="<token>"
//   dart run tool/backfill_listing_coordinates.dart
//
// Dry run (geocode + report, no writes):
//   $env:DRY_RUN="1"; dart run tool/backfill_listing_coordinates.dart
//
// Optional: LIMIT=100 to cap how many listings are processed this run.

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const _pageSize = 200;

Future<void> main() async {
  final env = Platform.environment;
  final supabaseUrl = (env['SUPABASE_URL'] ?? '').replaceAll(RegExp(r'/+$'), '');
  final serviceKey = env['SUPABASE_SERVICE_ROLE_KEY'] ?? '';
  final mapboxToken = env['MAPBOX_ACCESS_TOKEN'] ?? '';
  final dryRun = (env['DRY_RUN'] ?? '').isNotEmpty;
  final limit = int.tryParse(env['LIMIT'] ?? '') ?? 0;

  if (supabaseUrl.isEmpty || serviceKey.isEmpty || mapboxToken.isEmpty) {
    stderr.writeln(
      'Missing config. Set SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY and '
      'MAPBOX_ACCESS_TOKEN.',
    );
    exitCode = 2;
    return;
  }

  final headers = {
    'apikey': serviceKey,
    'Authorization': 'Bearer $serviceKey',
    'Content-Type': 'application/json',
    'Prefer': 'return=minimal',
  };

  var processed = 0;
  var updated = 0;
  var skipped = 0;
  var failed = 0;

  while (limit == 0 || processed < limit) {
    final remaining =
        limit == 0 ? _pageSize : (limit - processed).clamp(1, _pageSize);
    final listings = await _fetchMissing(
      supabaseUrl,
      headers,
      limit: remaining,
    );
    if (listings.isEmpty) break;

    for (final row in listings) {
      if (limit != 0 && processed >= limit) break;
      processed++;

      final id = row['id'];
      final query = _queryFor(row);
      if (id == null || query.isEmpty) {
        skipped++;
        continue;
      }

      final point = await _geocode(mapboxToken, query);
      if (point == null) {
        failed++;
        stdout.writeln('  x  #$id  no match  "$query"');
        continue;
      }

      // Reject anything outside Balrampur district — a far-away pin is worse
      // than no pin (address-only directions still work).
      if (!_inDistrict(point['lat'] as double, point['lng'] as double)) {
        skipped++;
        stdout.writeln(
          '  x  #$id  out-of-district  "$query"  =>  ${point['lat']}, ${point['lng']}',
        );
        continue;
      }

      final address = point['place'] as String;
      stdout.writeln(
        '  -> #$id  "$query"  =>  ${point['lat']}, ${point['lng']}  ($address)',
      );

      if (dryRun) {
        updated++;
      } else if (await _update(
        supabaseUrl,
        headers,
        id as int,
        point['lat'] as double,
        point['lng'] as double,
        address,
      )) {
        updated++;
      } else {
        failed++;
      }
    }

    if (listings.length < remaining) break;
  }

  stdout.writeln(
    '\nDone. processed=$processed  ${dryRun ? 'would-update' : 'updated'}=$updated  '
    'skipped=$skipped  failed=$failed',
  );
}

Future<List<Map<String, dynamic>>> _fetchMissing(
  String base,
  Map<String, String> headers, {
  required int limit,
}) async {
  final uri = Uri.parse(
    '$base/rest/v1/listings'
    '?select=id,title,location,district'
    '&latitude=is.null&longitude=is.null'
    '&order=id.asc'
    '&limit=$limit',
  );
  final res = await http.get(uri, headers: headers);
  if (res.statusCode >= 300) {
    stderr.writeln('Fetch failed (${res.statusCode}): ${res.body}');
    exitCode = 1;
    return const [];
  }
  final decoded = jsonDecode(res.body) as List;
  return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

/// A Mapbox search string built from the listing's address parts, or empty
/// when there is nothing to geocode. Landmark-relative words ("beside",
/// "near") are stripped so "beside CMS School" resolves to "CMS School".
String _queryFor(Map<String, dynamic> row) {
  final location = _cleanLandmark((row['location'] ?? '').toString().trim());
  if (location.isEmpty) return '';
  final district = (row['district'] ?? '').toString().trim();
  return [location, district, 'Uttar Pradesh, India']
      .where((s) => s.isNotEmpty)
      .join(', ');
}

final RegExp _relativeWords = RegExp(
  r'\b(?:near|nearby|near by|beside|besides|adjacent to|next to|'
  r'close to|near to|opposite to|opposite|opp|behind|in front of|'
  r'outside|inside|around)\b',
  caseSensitive: false,
);

String _cleanLandmark(String value) {
  var q = value.replaceAll(_relativeWords, ' ');
  q = q.replaceAll(RegExp(r'\s+'), ' ').trim();
  return q.replaceAll(RegExp(r'^[\s,;:\-]+|[\s,;:\-]+$'), '').trim();
}

/// Balrampur district bounds (+ ~0.15° margin) — keep in sync with
/// `MapConstants.withinDistrict` in the app.
bool _inDistrict(double lat, double lng) =>
    lat >= 26.65 && lat <= 28.10 && lng >= 81.65 && lng <= 83.10;

Future<Map<String, dynamic>?> _geocode(String token, String query) async {
  // Bounding box around Balrampur district (+ ~15 km margin) so Mapbox never
  // returns a same-named place hundreds of km away. Format: minLon,minLat,maxLon,maxLat.
  const bbox = '81.65,26.65,83.10,28.10';
  final uri = Uri.parse(
    'https://api.mapbox.com/geocoding/v5/mapbox.places/'
    '${Uri.encodeComponent(query)}.json'
    '?access_token=$token&limit=1&country=IN&bbox=$bbox',
  );
  for (var attempt = 0; attempt < 3; attempt++) {
    final res = await http.get(uri);
    if (res.statusCode == 429) {
      await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
      continue;
    }
    if (res.statusCode >= 300) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final features = (body['features'] as List?) ?? const [];
    if (features.isEmpty) return null;
    final f = features.first as Map<String, dynamic>;
    final center = (f['center'] as List?) ?? const [];
    if (center.length < 2) return null;
    return {
      'lng': (center[0] as num).toDouble(),
      'lat': (center[1] as num).toDouble(),
      'place': f['place_name']?.toString() ?? '',
    };
  }
  return null;
}

Future<bool> _update(
  String base,
  Map<String, String> headers,
  int id,
  double lat,
  double lng,
  String address,
) async {
  final uri = Uri.parse('$base/rest/v1/listings?id=eq.$id');
  final res = await http.patch(
    uri,
    headers: headers,
    body: jsonEncode({'latitude': lat, 'longitude': lng, 'address': address}),
  );
  if (res.statusCode >= 300) {
    stderr.writeln('  ! update failed for #$id (${res.statusCode}): ${res.body}');
    return false;
  }
  return true;
}
