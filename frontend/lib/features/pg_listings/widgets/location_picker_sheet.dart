import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/location_preset.dart';

/// Modal bottom sheet allowing the user to search/select a locality
/// (with coordinates for nearby lookup), use current GPS, or enter a custom location.
class LocationPickerSheet extends StatefulWidget {
  const LocationPickerSheet({
    super.key,
    required this.currentLocation,
    this.onUseCurrentLocation,
  });

  final SelectedLocation currentLocation;
  final Future<SelectedLocation?> Function()? onUseCurrentLocation;

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  late final TextEditingController _customController;
  String _searchText = '';
  bool _isDetectingGps = false;

  @override
  void initState() {
    super.initState();
    _customController =
        TextEditingController(text: widget.currentLocation.label);
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _submitQuery(String raw) {
    final String text = raw.trim();
    if (text.isEmpty) return;
    final SelectedLocation resolved =
        SelectedLocation.matchByQuery(text) ?? SelectedLocation(label: text);
    Navigator.of(context).pop(resolved);
  }

  Future<void> _handleUseGps() async {
    if (widget.onUseCurrentLocation == null || _isDetectingGps) return;
    setState(() => _isDetectingGps = true);
    try {
      final SelectedLocation? gpsLoc = await widget.onUseCurrentLocation!();
      if (!mounted) return;
      if (gpsLoc != null) {
        Navigator.of(context).pop(gpsLoc);
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingGps = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets viewInsets = MediaQuery.of(context).viewInsets;
    final String queryLower = _searchText.trim().toLowerCase();
    final List<SelectedLocation> filteredPresets = SelectedLocation.quickCities
        .where(
          (SelectedLocation loc) =>
              queryLower.isEmpty ||
              loc.label.toLowerCase().contains(queryLower),
        )
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Change Location',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Search by place name, choose a locality, or use GPS coordinates.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _customController,
              textInputAction: TextInputAction.search,
              onChanged: (String value) => setState(() => _searchText = value),
              decoration: InputDecoration(
                labelText: 'Search Area, Address, or "lat, lng"',
                hintText: 'e.g. Koramangala, Pallavaram, Hinjewadi',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Apply custom location',
                  onPressed: () => _submitQuery(_customController.text),
                  icon: const Icon(Icons.check_circle_outline_rounded),
                ),
              ),
              onSubmitted: _submitQuery,
            ),
            if (widget.onUseCurrentLocation != null) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isDetectingGps ? null : _handleUseGps,
                icon: _isDetectingGps
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 18),
                label: Text(
                  _isDetectingGps
                      ? 'Detecting GPS location...'
                      : 'Use Current GPS Location',
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              'Popular Localities',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            if (filteredPresets.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No preset localities match "$_searchText". Tap check to apply custom location.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              ...filteredPresets.map((SelectedLocation loc) {
                final bool isSelected =
                    loc.label == widget.currentLocation.label;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Icons.location_on_outlined,
                    color: isSelected ? AppTheme.teal : AppTheme.deepBlue,
                  ),
                  title: Text(
                    loc.label,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(Icons.check_rounded, color: AppTheme.teal)
                      : null,
                  onTap: () => Navigator.of(context).pop(loc),
                );
              }),
          ],
        ),
      ),
    );
  }
}

