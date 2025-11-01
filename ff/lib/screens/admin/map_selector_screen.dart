import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';

class MapSelectorScreen extends StatefulWidget {
  const MapSelectorScreen({super.key});

  @override
  State<MapSelectorScreen> createState() => _MapSelectorScreenState();
}

class _MapSelectorScreenState extends State<MapSelectorScreen> {
  LatLng _selectedLocation = LatLng(33.8869, 9.5375);
  String? _selectedAddress;
  bool _isLoading = false;
  final TextEditingController _addressController = TextEditingController();
  final MapController _mapController = MapController();

  Future<void> _getAddress(LatLng position) async {
    setState(() => _isLoading = true);
    HttpClient? client;
    try {
      client = HttpClient()
        ..badCertificateCallback =
            (X509Certificate cert, String host, int port) => true;

      final request = await client.getUrl(Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1',
      ));

      final response = await request.close();
      final data = await response.transform(utf8.decoder).join();

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(data);
        setState(() {
          _selectedAddress = jsonData['display_name'] ?? 'Unknown address';
          _addressController.text = _selectedAddress!;
        });
      }
    } finally {
      client?.close();
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // Define modern, fixed colors for key elements
    const Color fixedPrimary = Color(0xFF2563EB); // Modern blue
    const Color fixedOnPrimary = Colors.white;
    const Color fixedSurface = Color(0xFFF3F4F6); // Light gray
    const Color fixedOnSurface = Color(0xFF111827); // Dark gray

    return Scaffold(
      backgroundColor: fixedSurface,
      appBar: AppBar(
        backgroundColor: fixedSurface,
        elevation: 0,
        title: const Text(
          'Select Location',
          style: TextStyle(
            color: fixedOnSurface,
            fontWeight: FontWeight.bold,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: fixedOnSurface),
          onPressed: () => Navigator.pop(context),
        ),
        iconTheme: const IconThemeData(color: fixedOnSurface),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: TextFormField(
              controller: _addressController,
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'Selected Location',
                floatingLabelBehavior: FloatingLabelBehavior.never,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 18),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close_rounded, color: fixedOnSurface),
                  onPressed: () {
                    setState(() {
                      _selectedAddress = null;
                      _addressController.clear();
                    });
                  },
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 8),
                  child: Icon(Icons.location_on_rounded, color: fixedPrimary),
                ),
              ),
              style: const TextStyle(
                fontSize: 16,
                color: fixedOnSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      center: _selectedLocation,
                      zoom: 6.0,
                      interactiveFlags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      onTap: (tapPosition, latLng) {
                        setState(() => _selectedLocation = latLng);
                        _getAddress(latLng);
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.app',
                        subdomains: ['a', 'b', 'c'],
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selectedLocation,
                            builder: (ctx) => AnimatedScale(
                              duration: const Duration(milliseconds: 300),
                              scale: _selectedAddress != null ? 1.2 : 1.0,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: fixedPrimary.withOpacity(0.25),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.location_on_rounded,
                                  color: fixedPrimary,
                                  size: 44,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        right: 18,
                        bottom: 18,
                        child: Column(
                          children: [
                            FloatingActionButton(
                              heroTag: 'zoom_in',
                              mini: true,
                              backgroundColor: fixedPrimary,
                              foregroundColor: fixedOnPrimary,
                              elevation: 2,
                              onPressed: () => _mapController.move(
                                _mapController.center,
                                _mapController.zoom + 0.5,
                              ),
                              child: const Icon(Icons.add_rounded),
                            ),
                            const SizedBox(height: 10),
                            FloatingActionButton(
                              heroTag: 'zoom_out',
                              mini: true,
                              backgroundColor: fixedPrimary,
                              foregroundColor: fixedOnPrimary,
                              elevation: 2,
                              onPressed: () => _mapController.move(
                                _mapController.center,
                                _mapController.zoom - 0.5,
                              ),
                              child: const Icon(Icons.remove_rounded),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isLoading)
                  Container(
                    color: Colors.black.withOpacity(0.15),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(
                            color: fixedPrimary,
                            strokeWidth: 3,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Loading address...',
                            style: TextStyle(
                              color: fixedOnSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _selectedAddress == null
                  ? Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: fixedPrimary.withOpacity(0.08)),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Select a location on the map',
                        style: TextStyle(
                          color: fixedOnSurface.withOpacity(0.5),
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    )
                  : ElevatedButton(
                      onPressed: () => Navigator.pop(context, {
                        'address': _selectedAddress!,
                        'lat': _selectedLocation.latitude.toString(),
                        'lon': _selectedLocation.longitude.toString(),
                      }),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: fixedPrimary,
                        foregroundColor: fixedOnPrimary,
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 3,
                        shadowColor: fixedPrimary.withOpacity(0.18),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_rounded, size: 22),
                          SizedBox(width: 10),
                          Text('Confirm Location'),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}