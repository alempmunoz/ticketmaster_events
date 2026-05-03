import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Calidad del Aire Colombia',
      theme: ThemeData(
        primarySwatch: Colors.green,
        useMaterial3: true,
      ),
      home: const AirQualityPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// Modelo de ciudad
class City {
  final String name;
  final double latitude;
  final double longitude;

  City({required this.name, required this.latitude, required this.longitude});
}

// Lista de ciudades de Colombia con sus coordenadas
final List<City> colombianCities = [
  City(name: 'Bogotá', latitude: 4.7110, longitude: -74.0721),
  City(name: 'Medellín', latitude: 6.2442, longitude: -75.5812),
  City(name: 'Cali', latitude: 3.4516, longitude: -76.5320),
  City(name: 'Barranquilla', latitude: 10.9685, longitude: -74.7813),
  City(name: 'Cartagena', latitude: 10.3910, longitude: -75.4794),
  City(name: 'Bucaramanga', latitude: 7.1193, longitude: -73.1227),
  City(name: 'Pereira', latitude: 4.8087, longitude: -75.6906),
  City(name: 'Santa Marta', latitude: 11.2408, longitude: -74.1990),
];

// Modelo de respuesta de la API
class AirQualityResponse {
  final Map<String, dynamic> hourlyData;
  final double latitude;
  final double longitude;

  AirQualityResponse({
    required this.hourlyData,
    required this.latitude,
    required this.longitude,
  });

  factory AirQualityResponse.fromJson(Map<String, dynamic> json) {
    return AirQualityResponse(
      hourlyData: json['hourly'] ?? {},
      latitude: json['latitude']?.toDouble() ?? 0.0,
      longitude: json['longitude']?.toDouble() ?? 0.0,
    );
  }
}

// Widget principal
class AirQualityPage extends StatefulWidget {
  const AirQualityPage({super.key});

  @override
  State<AirQualityPage> createState() => _AirQualityPageState();
}

class _AirQualityPageState extends State<AirQualityPage> {
  City? _selectedCity;
  DateTime? _selectedDate;
  double _exposureHours = 1.0;
  bool _isLoading = false;
  String? _result;
  String? _errorMessage;

  // Función para consultar la API
  Future<AirQualityResponse> fetchAirQuality(
      double latitude, double longitude, String selectedDate) async {
    final url = Uri.parse(
        'https://air-quality-api.open-meteo.com/v1/air-quality?latitude=$latitude&longitude=$longitude&hourly=pm2_5&start_date=$selectedDate&end_date=$selectedDate&timezone=auto');

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        return AirQualityResponse.fromJson(jsonDecode(response.body));
      } else {
        throw Exception('Error al cargar datos: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  // Calcular el índice de exposición
  double calculateExposureIndex(double pm25Concentration, double exposureHours) {
    double rawIndex = (pm25Concentration * exposureHours) / 100;
    if (rawIndex > 10) rawIndex = 10;
    return double.parse(rawIndex.toStringAsFixed(1));
  }

  // Obtener nivel de riesgo
  String getRiskLevel(double index) {
    if (index <= 2.0) return '🟢 Bajo';
    if (index <= 5.0) return '🟡 Moderado';
    if (index <= 8.0) return '🟠 Alto';
    return '🔴 Muy Alto';
  }

  // Obtener color según nivel de riesgo
  Color getRiskColor(double index) {
    if (index <= 2.0) return Colors.green;
    if (index <= 5.0) return Colors.orange;
    if (index <= 8.0) return Colors.deepOrange;
    return Colors.red;
  }

  // Función principal para calcular el riesgo
  Future<void> _calculateRisk() async {
    if (_selectedCity == null) {
      setState(() {
        _errorMessage = 'Por favor, selecciona una ciudad';
      });
      return;
    }

    if (_selectedDate == null) {
      setState(() {
        _errorMessage = 'Por favor, selecciona una fecha';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _result = null;
      _errorMessage = null;
    });

    try {
      final city = _selectedCity!;
      final formattedDate = _selectedDate!.toIso8601String().split('T').first;

      final airQualityData = await fetchAirQuality(
        city.latitude,
        city.longitude,
        formattedDate,
      );

      final List<dynamic> hourlyPM25 = airQualityData.hourlyData['pm2_5'] ?? [];

      if (hourlyPM25.isEmpty) {
        throw Exception('No hay datos de PM2.5 para esta fecha');
      }

      // Calcular promedio de PM2.5
      double sum = 0.0;
      for (var value in hourlyPM25) {
        sum += value.toDouble();
      }
      final double avgPM25 = sum / hourlyPM25.length;

      // Calcular índice de exposición
      final double exposureIndex = calculateExposureIndex(avgPM25, _exposureHours);
      final String riskLevel = getRiskLevel(exposureIndex);
      final Color riskColor = getRiskColor(exposureIndex);

      setState(() {
        _result = '''
📊 RESULTADOS:

📍 Ciudad: ${city.name}
📅 Fecha: $formattedDate
⏱️ Horas de exposición: $_exposureHours h

🌫️ PM2.5 promedio: ${avgPM25.toStringAsFixed(1)} µg/m³

⚠️ Índice de exposición: $exposureIndex / 10
🎯 Nivel de riesgo: $riskLevel

💡 Recomendación: ${_getRecommendation(riskLevel)}
        ''';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  String _getRecommendation(String riskLevel) {
    if (riskLevel.contains('Bajo')) {
      return 'Puedes realizar actividades al aire libre con normalidad.';
    } else if (riskLevel.contains('Moderado')) {
      return 'Personas sensibles deberían reducir actividades prolongadas.';
    } else if (riskLevel.contains('Alto')) {
      return 'Evita actividades intensas al aire libre. Usa mascarilla si es necesario.';
    } else {
      return 'Evita salir a menos que sea necesario. Usa mascarilla N95.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calidad del Aire Colombia'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Selector de ciudad
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🏙️ Selecciona una ciudad',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<City>(
                      value: _selectedCity,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Elige una ciudad',
                      ),
                      items: colombianCities.map((city) {
                        return DropdownMenuItem(
                          value: city,
                          child: Text(city.name),
                        );
                      }).toList(),
                      onChanged: (City? newValue) {
                        setState(() {
                          _selectedCity = newValue;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),

            // Selector de fecha
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📅 Selecciona una fecha',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      title: Text(
                        _selectedDate == null
                            ? 'No hay fecha seleccionada'
                            : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                      ),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                          helpText: 'Selecciona una fecha',
                        );
                        if (picked != null && picked != _selectedDate) {
                          setState(() {
                            _selectedDate = picked;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),

            // Selector de horas de exposición
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '⏰ Horas de exposición al aire libre',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _exposureHours,
                            min: 0.5,
                            max: 24,
                            divisions: 47,
                            label: '$_exposureHours horas',
                            onChanged: (value) {
                              setState(() {
                                _exposureHours = double.parse(value.toStringAsFixed(1));
                              });
                            },
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${_exposureHours.toStringAsFixed(1)} h',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Botón de calcular
            ElevatedButton(
              onPressed: _isLoading ? null : _calculateRisk,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Calcular Riesgo',
                      style: TextStyle(fontSize: 18),
                    ),
            ),
            const SizedBox(height: 20),

            // Mensaje de error
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[100],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),

            // Resultado
            if (_result != null)
              Card(
                elevation: 4,
                color: Colors.green[50],
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    _result!,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}