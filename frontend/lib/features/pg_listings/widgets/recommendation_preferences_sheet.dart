import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/location_preset.dart';
import '../models/recommendation_model.dart';

/// Modal bottom sheet for managing persisted Smart Recommendation preferences.
/// Stored in MongoDB on the user's profile and intentionally separate from
/// All PG browsing filters.
class RecommendationPreferencesSheet extends StatefulWidget {
  const RecommendationPreferencesSheet({
    super.key,
    required this.initialPreferences,
    required this.currentAreaLocation,
    required this.onSave,
    required this.onReset,
  });

  final RecommendationPreferences initialPreferences;
  final SelectedLocation currentAreaLocation;
  final Future<String?> Function(RecommendationPreferences preferences) onSave;
  final Future<String?> Function() onReset;

  @override
  State<RecommendationPreferencesSheet> createState() =>
      _RecommendationPreferencesSheetState();
}

class _RecommendationPreferencesSheetState
    extends State<RecommendationPreferencesSheet> {
  late final TextEditingController _locationController;
  late final TextEditingController _minRentController;
  late final TextEditingController _maxRentController;

  double? _latitude;
  double? _longitude;
  String? _genderPreference;
  String? _roomType;
  String? _foodPreference;
  int? _sharingPreference;
  late double _maxDistanceKm;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final RecommendationPreferences initial = widget.initialPreferences;
    _locationController =
        TextEditingController(text: initial.preferredLocation ?? '');
    _minRentController =
        TextEditingController(text: initial.minRent?.toString() ?? '');
    _maxRentController =
        TextEditingController(text: initial.maxRent?.toString() ?? '');
    _latitude = initial.latitude;
    _longitude = initial.longitude;
    _genderPreference = initial.genderPreference;
    _roomType = initial.roomType;
    _foodPreference = initial.foodPreference;
    _sharingPreference = initial.sharingPreference;
    _maxDistanceKm = initial.maxDistanceKm.clamp(1, 100);
  }

  @override
  void dispose() {
    _locationController.dispose();
    _minRentController.dispose();
    _maxRentController.dispose();
    super.dispose();
  }

  void _selectPresetLocation(SelectedLocation preset) {
    setState(() {
      _locationController.text = preset.label;
      _latitude = preset.latitude;
      _longitude = preset.longitude;
      _errorMessage = null;
    });
  }

  void _onLocationChanged(String value) {
    final SelectedLocation? matched = SelectedLocation.matchByQuery(value);
    if (matched != null &&
        matched.label.toLowerCase() == value.trim().toLowerCase()) {
      _latitude = matched.latitude;
      _longitude = matched.longitude;
    } else {
      _latitude = null;
      _longitude = null;
    }
  }

  Future<void> _submitSave() async {
    final String minText = _minRentController.text.trim();
    final String maxText = _maxRentController.text.trim();

    final int? minRent = minText.isEmpty ? null : int.tryParse(minText);
    final int? maxRent = maxText.isEmpty ? null : int.tryParse(maxText);

    if (minText.isNotEmpty && (minRent == null || minRent < 0)) {
      setState(() => _errorMessage = 'Enter a valid non-negative minimum rent.');
      return;
    }
    if (maxText.isNotEmpty && (maxRent == null || maxRent < 0)) {
      setState(() => _errorMessage = 'Enter a valid non-negative maximum rent.');
      return;
    }
    if (minRent != null && maxRent != null && maxRent < minRent) {
      setState(
        () => _errorMessage =
            'Maximum rent must be greater than or equal to minimum rent.',
      );
      return;
    }

    final String rawLoc = _locationController.text.trim();
    double? lat = _latitude;
    double? lng = _longitude;
    if (rawLoc.isNotEmpty && (lat == null || lng == null)) {
      final SelectedLocation? matched = SelectedLocation.matchByQuery(rawLoc);
      if (matched != null && matched.hasCoordinates) {
        lat = matched.latitude;
        lng = matched.longitude;
      }
    }

    final RecommendationPreferences updated = RecommendationPreferences(
      preferredLocation: rawLoc.isEmpty ? null : rawLoc,
      latitude: rawLoc.isEmpty ? null : lat,
      longitude: rawLoc.isEmpty ? null : lng,
      minRent: minRent,
      maxRent: maxRent,
      genderPreference: _genderPreference,
      roomType: _roomType,
      foodPreference: _foodPreference,
      sharingPreference: _sharingPreference,
      maxDistanceKm: _maxDistanceKm.roundToDouble(),
    );

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final String? error = await widget.onSave(updated);
    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = error;
      });
    }
  }

  Future<void> _submitReset() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final String? error = await widget.onReset();
    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets viewInsets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + viewInsets.bottom),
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
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Recommendation Preferences',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Saved to your profile to personalize Smart Matches',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _isSubmitting ? null : _submitReset,
                  child: const Text('Reset'),
                ),
              ],
            ),
            if (_errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                style: const TextStyle(
                  color: AppTheme.errorColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _locationController,
              onChanged: _onLocationChanged,
              decoration: InputDecoration(
                labelText: 'Preferred Location',
                hintText: 'e.g. Koramangala, Pallavaram',
                prefixIcon: const Icon(Icons.location_on_outlined),
                suffixIcon: _locationController.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear location',
                        onPressed: () {
                          setState(() {
                            _locationController.clear();
                            _latitude = null;
                            _longitude = null;
                          });
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                ActionChip(
                  avatar: const Icon(
                    Icons.my_location_rounded,
                    size: 16,
                    color: AppTheme.deepBlue,
                  ),
                  label: Text(
                    'Use ${widget.currentAreaLocation.label}',
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: _isSubmitting
                      ? null
                      : () => _selectPresetLocation(widget.currentAreaLocation),
                ),
                ...SelectedLocation.quickCities.take(4).map(
                      (SelectedLocation city) => ActionChip(
                        label: Text(city.label.split(',').first),
                        onPressed: _isSubmitting
                            ? null
                            : () => _selectPresetLocation(city),
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _minRentController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Min Rent (₹)',
                      hintText: '6000',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _maxRentController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Max Rent (₹)',
                      hintText: '14000',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Max Acceptable Distance',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Within ${_maxDistanceKm.round()} km',
                  style: const TextStyle(
                    color: AppTheme.deepBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            Slider(
              value: _maxDistanceKm.clamp(1, 50),
              min: 1,
              max: 50,
              divisions: 49,
              label: '${_maxDistanceKm.round()} km',
              activeColor: AppTheme.teal,
              onChanged: _isSubmitting
                  ? null
                  : (double value) => setState(() => _maxDistanceKm = value),
            ),
            const SizedBox(height: 8),
            Text(
              'Gender Preference',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                _choiceChip('Boys', 'boys', _genderPreference, (String? val) {
                  setState(() => _genderPreference = val);
                }),
                _choiceChip('Girls', 'girls', _genderPreference, (String? val) {
                  setState(() => _genderPreference = val);
                }),
                _choiceChip('Unisex', 'unisex', _genderPreference,
                    (String? val) {
                  setState(() => _genderPreference = val);
                }),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Room Type',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                _choiceChip('AC', 'AC', _roomType, (String? val) {
                  setState(() => _roomType = val);
                }),
                _choiceChip('Non-AC', 'Non-AC', _roomType, (String? val) {
                  setState(() => _roomType = val);
                }),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Food Availability',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                _choiceChip('With Food', 'with_food', _foodPreference,
                    (String? val) {
                  setState(() => _foodPreference = val);
                }),
                _choiceChip('Without Food', 'without_food', _foodPreference,
                    (String? val) {
                  setState(() => _foodPreference = val);
                }),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Sharing Preference',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <int>[1, 2, 3, 4, 5].map((int count) {
                final bool selected = _sharingPreference == count;
                return ChoiceChip(
                  label: Text('$count Sharing'),
                  selected: selected,
                  selectedColor: AppTheme.softTeal,
                  onSelected: _isSubmitting
                      ? null
                      : (bool isSelected) {
                          setState(
                            () => _sharingPreference = isSelected ? count : null,
                          );
                        },
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _isSubmitting ? null : _submitSave,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                _isSubmitting
                    ? 'Saving & Updating Matches...'
                    : 'Save Preferences',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AppTheme.deepBlue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choiceChip(
    String label,
    String value,
    String? groupValue,
    ValueChanged<String?> onChanged,
  ) {
    final bool selected = groupValue == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.softTeal,
      onSelected: _isSubmitting
          ? null
          : (bool isSelected) => onChanged(isSelected ? value : null),
    );
  }
}
