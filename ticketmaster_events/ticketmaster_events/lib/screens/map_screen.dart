import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/ticketmaster_service.dart';
import '../models/event.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? mapController;
  LatLng? userLocation;
  Set<Marker> markers = {};
  final TicketmasterService service = TicketmasterService();
  List<Event> events = [];

  // Filtros
  String? cityFilter;
  String? keywordFilter;
  String? categoryFilter;

  @override
  void initState() {
    super.initState();
    _requestPermissionsAndLocation();
  }

  Future<void> _requestPermissionsAndLocation() async {
    await Permission.location.request();
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // mostrar mensaje
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }
    }

    Position position = await Geolocator.getCurrentPosition();
    setState(() {
      userLocation = LatLng(position.latitude, position.longitude);
    });
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    if (userLocation == null) return;

    final eventsList = await service.fetchEvents(
      lat: userLocation!.latitude,
      lng: userLocation!.longitude,
      city: cityFilter,
      keyword: keywordFilter,
      category: categoryFilter,
    );

    setState(() {
      events = eventsList;
      _updateMarkers();
    });
  }

  void _updateMarkers() {
    Set<Marker> newMarkers = {};

    // Marcador del usuario
    if (userLocation != null) {
      newMarkers.add(Marker(
        markerId: const MarkerId('user'),
        position: userLocation!,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        infoWindow: const InfoWindow(title: 'Tu ubicación'),
      ));
    }

    // Marcadores de eventos
    for (var event in events) {
      newMarkers.add(Marker(
        markerId: MarkerId(event.id),
        position: LatLng(event.lat, event.lng),
        infoWindow: InfoWindow(
          title: event.name,
          snippet: '${event.venue} - ${event.date}',
          onTap: () {
            _showEventDetails(event);
          },
        ),
      ));
    }

    setState(() {
      markers = newMarkers;
    });
  }

  void _showEventDetails(Event event) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(event.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Lugar: ${event.venue}'),
            const SizedBox(height: 8),
            Text('Fecha: ${event.date}'),
            const SizedBox(height: 8),
            Text('Más info: ${event.url}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (_) {
        String? tempCity = cityFilter;
        String? tempKeyword = keywordFilter;
        String? tempCategory = categoryFilter;

        return AlertDialog(
          title: const Text('Filtros'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                decoration: const InputDecoration(labelText: 'Ciudad'),
                onChanged: (val) => tempCity = val,
              ),
              TextField(
                decoration: const InputDecoration(labelText: 'Palabra clave'),
                onChanged: (val) => tempKeyword = val,
              ),
              TextField(
                decoration: const InputDecoration(labelText: 'Categoría'),
                onChanged: (val) => tempCategory = val,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  cityFilter = tempCity;
                  keywordFilter = tempKeyword;
                  categoryFilter = tempCategory;
                });
                _loadEvents();
                Navigator.pop(context);
              },
              child: const Text('Aplicar'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (userLocation == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Eventos cercanos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(
          target: userLocation!,
          zoom: 12,
        ),
        onMapCreated: (controller) => mapController = controller,
        markers: markers,
        myLocationEnabled: true,
        myLocationButtonEnabled: true,
      ),
    );
  }
}