import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/pg_filter_model.dart';

/// Modal bottom sheet supporting all 6 PG listing filters:
/// Location, Min/Max Rent, Gender Type, Room Type, Food Option, and Sharing.
class PgFilterSheet extends StatefulWidget {
  const PgFilterSheet({
    super.key,
    required this.initialFilter,
  });

  final PgFilter initialFilter;

  @override
  State<PgFilterSheet> createState() => _PgFilterSheetState();
}

class _PgFilterSheetState extends State<PgFilterSheet> {
  late final TextEditingController _locationController;
  late final TextEditingController _minRentController;
  late final TextEditingController _maxRentController;

  String? _genderType;
  String? _roomType;
  String? _food;
  int? _sharing;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _locationController =
        TextEditingController(text: widget.initialFilter.location);
    _minRentController = TextEditingController(
      text: widget.initialFilter.minRent?.toString() ?? '',
    );
    _maxRentController = TextEditingController(
      text: widget.initialFilter.maxRent?.toString() ?? '',
    );
    _genderType = widget.initialFilter.genderType;
    _roomType = widget.initialFilter.roomType;
    _food = widget.initialFilter.food;
    _sharing = widget.initialFilter.sharing;
  }

  @override
  void dispose() {
    _locationController.dispose();
    _minRentController.dispose();
    _maxRentController.dispose();
    super.dispose();
  }

  void _apply() {
    final String minText = _minRentController.text.trim();
    final String maxText = _maxRentController.text.trim();

    final int? minRent = minText.isEmpty ? null : int.tryParse(minText);
    final int? maxRent = maxText.isEmpty ? null : int.tryParse(maxText);

    if (minText.isNotEmpty && (minRent == null || minRent < 0)) {
      setState(() => _validationError = 'Enter a valid non-negative minimum rent.');
      return;
    }
    if (maxText.isNotEmpty && (maxRent == null || maxRent < 0)) {
      setState(() => _validationError = 'Enter a valid non-negative maximum rent.');
      return;
    }
    if (minRent != null && maxRent != null && maxRent < minRent) {
      setState(
        () => _validationError =
            'Maximum rent must be greater than or equal to minimum rent.',
      );
      return;
    }

    Navigator.of(context).pop(
      widget.initialFilter.copyWith(
        location: _locationController.text.trim(),
        minRent: minRent,
        clearMinRent: minRent == null,
        maxRent: maxRent,
        clearMaxRent: maxRent == null,
        genderType: _genderType,
        clearGenderType: _genderType == null,
        roomType: _roomType,
        clearRoomType: _roomType == null,
        food: _food,
        clearFood: _food == null,
        sharing: _sharing,
        clearSharing: _sharing == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets viewInsets = MediaQuery.of(context).viewInsets;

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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Filter PG Listings',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop(
                      widget.initialFilter.cleared().copyWith(
                            search: widget.initialFilter.search,
                          ),
                    );
                  },
                  child: const Text('Reset'),
                ),
              ],
            ),
            if (_validationError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _validationError!,
                style: const TextStyle(
                  color: AppTheme.errorColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _locationController,
              decoration: const InputDecoration(
                labelText: 'Location / Area',
                hintText: 'e.g. Koramangala, Indiranagar',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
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
                      hintText: '5000',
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
                      hintText: '15000',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Gender Type',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                _choiceChip('Boys', 'boys', _genderType, (String? v) {
                  setState(() => _genderType = v);
                }),
                _choiceChip('Girls', 'girls', _genderType, (String? v) {
                  setState(() => _genderType = v);
                }),
                _choiceChip('Unisex', 'unisex', _genderType, (String? v) {
                  setState(() => _genderType = v);
                }),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Room Type',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                _choiceChip('AC', 'AC', _roomType, (String? v) {
                  setState(() => _roomType = v);
                }),
                _choiceChip('Non-AC', 'Non-AC', _roomType, (String? v) {
                  setState(() => _roomType = v);
                }),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Food Availability',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                _choiceChip('With Food', 'with_food', _food, (String? v) {
                  setState(() => _food = v);
                }),
                _choiceChip('No Food', 'without_food', _food, (String? v) {
                  setState(() => _food = v);
                }),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Sharing Type',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <int>[1, 2, 3, 4, 5].map((int count) {
                final bool selected = _sharing == count;
                return ChoiceChip(
                  label: Text('$count Sharing'),
                  selected: selected,
                  onSelected: (bool isSelected) {
                    setState(() => _sharing = isSelected ? count : null);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _apply,
              child: const Text('Apply Filters'),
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
    ValueChanged<String?> onSelected,
  ) {
    final bool selected = groupValue == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (bool isSelected) {
        onSelected(isSelected ? value : null);
      },
    );
  }
}

