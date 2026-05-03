import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/event.dart';

class TicketmasterService {
  final String apiKey = dotenv.env['TICKETMASTER_API_KEY'] ?? '';

  Future<List<Event>> fetchEvents({
    required double lat,
    required double lng,
    String? city,
    String? keyword,
    String? category,
  }) async {
    // Radio de 5 km
    double radius = 5.0;

    String url =
        'https://app.ticketmaster.com/discovery/v2/events.json?apikey=$apiKey'
        '&latlong=$lat,$lng&radius=$radius&unit=km';

    if (city != null && city.isNotEmpty) {
      url += '&city=$city';
    }
    if (keyword != null && keyword.isNotEmpty) {
      url += '&keyword=$keyword';
    }
    if (category != null && category.isNotEmpty) {
      url += '&classificationName=$category';
    }

    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final events = <Event>[];

      final embedded = data['_embedded'];
      if (embedded != null && embedded['events'] != null) {
        for (var ev in embedded['events']) {
          final venue = ev['_embedded']['venues'][0];
          final lat = double.tryParse(venue['location']['latitude']?.toString() ?? '0');
          final lng = double.tryParse(venue['location']['longitude']?.toString() ?? '0');

          if (lat != null && lng != null) {
            events.add(Event(
              id: ev['id'],
              name: ev['name'],
              lat: lat,
              lng: lng,
              date: ev['dates']['start']['localDate'] ?? 'Sin fecha',
              venue: venue['name'],
              url: ev['url'],
            ));
          }
        }
      }
      return events;
    } else {
      throw Exception('Error cargando eventos');
    }
  }
}