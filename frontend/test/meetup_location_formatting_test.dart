import 'package:flutter_test/flutter_test.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';

void main() {
  group('Reverse-Geocode Address Formatting', () {
    test('formats Block, Society, City, Country correctly', () {
      final addr = {
        'neighbourhood': 'C Block',
        'suburb': 'PIA Housing Scheme',
        'city': 'Lahore',
        'country': 'Pakistan',
      };
      final formatted = CurrentLocation.formatNominatimAddress(addr);
      expect(formatted, 'C Block, PIA Housing Scheme, Lahore, Pakistan');
    });

    test('deduplicates overlapping suburb and neighbourhood without redundancy', () {
      final addr = {
        'neighbourhood': 'Johar Town L Block',
        'suburb': 'Johar Town',
        'municipality': 'Lahore City Tehsil',
        'country': 'Pakistan',
      };
      final formatted = CurrentLocation.formatNominatimAddress(addr);
      expect(formatted, 'Johar Town L Block, Lahore, Pakistan');
    });

    test('formats road, city, country when neighbourhood is not available', () {
      final addr = {
        'road': 'Abdul Haq Road',
        'city': 'Lahore',
        'country': 'Pakistan',
      };
      final formatted = CurrentLocation.formatNominatimAddress(addr);
      expect(formatted, 'Abdul Haq Road, Lahore, Pakistan');
    });

    test('formats village/hamlet with district/county', () {
      final addr = {
        'hamlet': 'Laluwal',
        'county': 'Lahore District',
        'country': 'Pakistan',
      };
      final formatted = CurrentLocation.formatNominatimAddress(addr);
      expect(formatted, 'Laluwal, Lahore, Pakistan');
    });

    test('handles amenity or landmark with distinct suburb', () {
      final addr = {
        'amenity': 'Racecourse Park',
        'suburb': 'G.O.R. - I',
        'city': 'Lahore',
        'country': 'Pakistan',
      };
      final formatted = CurrentLocation.formatNominatimAddress(addr);
      expect(formatted, 'Racecourse Park, G.O.R. - I, Lahore, Pakistan');
    });

    test('deduplicates amenity when it contains suburb name', () {
      final addr = {
        'amenity': 'Model Town Park',
        'suburb': 'Model Town',
        'city': 'Lahore',
        'country': 'Pakistan',
      };
      final formatted = CurrentLocation.formatNominatimAddress(addr);
      expect(formatted, 'Model Town Park, Lahore, Pakistan');
    });
  });

  group('Secure Meetup Card Location Resolution', () {
    String resolveLocation(SecureMeetup secureMeetup) {
      final info = secureMeetup.meetupinfo;
      final candidates = [
        info?.location,
        info?.locationName,
        info?.address,
        secureMeetup.location,
        secureMeetup.locationName,
        secureMeetup.address,
        secureMeetup.currentAddress,
      ];

      for (final candidate in candidates) {
        final trimmed = candidate?.trim();
        if (trimmed != null &&
            trimmed.isNotEmpty &&
            trimmed != 'Not known' &&
            trimmed != 'null' &&
            !trimmed.startsWith('Not Supported')) {
          return trimmed;
        }
      }

      final lat = (info?.latitude ?? secureMeetup.latitude)?.trim();
      final lng = (info?.longitude ?? secureMeetup.longitude)?.trim();
      if (lat != null && lat.isNotEmpty && lng != null && lng.isNotEmpty) {
        return '$lat, $lng';
      }

      return 'Location not specified';
    }

    test('resolves from linked meetup location for Adopter', () {
      final meetup = Meetup(
        meetupId: '10',
        location: 'C Block, PIA Housing Scheme, Lahore, Pakistan',
        latitude: '31.4501',
        longitude: '74.2600',
        adopterId: '1',
        donorId: '2',
      );
      final secure = SecureMeetup(
        secureMeetupId: '5',
        meetupId: '10',
        approval: 'Approved',
      );
      secure.meetupinfo = meetup;

      final resolved = resolveLocation(secure);
      expect(resolved, 'C Block, PIA Housing Scheme, Lahore, Pakistan');
      expect(resolved, isNot('Not known'));
    });

    test('resolves from linked meetup location for Donor', () {
      final meetup = Meetup(
        meetupId: '11',
        location: 'Johar Town L Block, Lahore, Pakistan',
        latitude: '31.4697',
        longitude: '74.2728',
        adopterId: '1',
        donorId: '2',
      );
      final secure = SecureMeetup(
        secureMeetupId: '6',
        meetupId: '11',
        approval: 'Pending',
        location: 'Johar Town L Block, Lahore, Pakistan',
      );
      secure.meetupinfo = meetup;

      final resolved = resolveLocation(secure);
      expect(resolved, 'Johar Town L Block, Lahore, Pakistan');
      expect(resolved, isNot('Not known'));
    });

    test('falls back across location_name or address on secure row', () {
      final secure = SecureMeetup(
        secureMeetupId: '7',
        meetupId: '12',
        locationName: 'Gulberg III, Lahore, Pakistan',
      );

      final resolved = resolveLocation(secure);
      expect(resolved, 'Gulberg III, Lahore, Pakistan');
      expect(resolved, isNot('Not known'));
    });

    test('falls back to coordinates if text address is missing or Not known', () {
      final meetup = Meetup(
        meetupId: '13',
        location: 'Not known',
        latitude: '31.5204',
        longitude: '74.3587',
      );
      final secure = SecureMeetup(
        secureMeetupId: '8',
        meetupId: '13',
      );
      secure.meetupinfo = meetup;

      final resolved = resolveLocation(secure);
      expect(resolved, '31.5204, 74.3587');
      expect(resolved, isNot('Not known'));
    });
  });

  group('Meetup and SecureMeetup JSON Deserialization', () {
    test('Meetup.fromJson extracts location from location_name or address', () {
      final m1 = Meetup.fromJson({'location_name': 'DHA Phase 5, Lahore, Pakistan'});
      expect(m1.location, 'DHA Phase 5, Lahore, Pakistan');
      expect(m1.locationName, 'DHA Phase 5, Lahore, Pakistan');
      expect(m1.address, 'DHA Phase 5, Lahore, Pakistan');

      final m2 = Meetup.fromJson({'address': 'Bahria Town, Lahore, Pakistan'});
      expect(m2.location, 'Bahria Town, Lahore, Pakistan');
    });

    test('SecureMeetup.fromJson extracts location, location_name, address', () {
      final sm = SecureMeetup.fromJson({
        'secure_meetup_id': '100',
        'meetup_id': '200',
        'location': 'Wapda Town, Lahore, Pakistan',
        'location_name': 'Wapda Town, Lahore, Pakistan',
        'latitude': '31.42',
        'longitude': '74.28',
      });
      expect(sm.location, 'Wapda Town, Lahore, Pakistan');
      expect(sm.locationName, 'Wapda Town, Lahore, Pakistan');
      expect(sm.address, 'Wapda Town, Lahore, Pakistan');
      expect(sm.latitude, '31.42');
      expect(sm.longitude, '74.28');
    });
  });
}
