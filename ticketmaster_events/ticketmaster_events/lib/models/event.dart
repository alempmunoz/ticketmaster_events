class Event {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final String date;
  final String venue;
  final String url;

  Event({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.date,
    required this.venue,
    required this.url,
  });
}