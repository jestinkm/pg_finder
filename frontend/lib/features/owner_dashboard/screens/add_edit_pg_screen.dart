import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/primary_button.dart';
import '../../pg_listings/models/pg_model.dart';
import '../../pg_listings/models/pg_upsert_request.dart';
import '../providers/owner_pg_provider.dart';

class _SelectedLocalPhoto {
  const _SelectedLocalPhoto({
    required this.file,
    required this.bytes,
  });

  final XFile file;
  final Uint8List bytes;
}

class AddEditPgScreen extends StatefulWidget {
  const AddEditPgScreen({
    super.key,
    this.existingPg,
    this.imagePicker,
  });

  final PgModel? existingPg;
  final ImagePicker? imagePicker;

  bool get isEditing => existingPg != null;

  @override
  State<AddEditPgScreen> createState() => _AddEditPgScreenState();
}

class _AddEditPgScreenState extends State<AddEditPgScreen> {
  static const List<String> _presetFeatures = <String>[
    'Wi-Fi',
    'CCTV',
    'Laundry',
    'Parking',
    'Power Backup',
    '24x7 Water',
    'Housekeeping',
    'Gym',
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _pgNameController;
  late final TextEditingController _contactController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  late final TextEditingController _minRentController;
  late final TextEditingController _maxRentController;
  final TextEditingController _customFeatureController = TextEditingController();

  late String _genderType;
  late String _roomType;
  late String _food;
  late Set<int> _sharing;
  late Set<String> _features;
  late List<String> _existingPhotoPaths;
  late bool _isActive;

  final List<_SelectedLocalPhoto> _selectedLocalPhotos =
      <_SelectedLocalPhoto>[];
  String? _formError;

  @override
  void initState() {
    super.initState();
    final PgModel? pg = widget.existingPg;

    _pgNameController = TextEditingController(text: pg?.pgName ?? '');
    _contactController = TextEditingController(text: pg?.contact ?? '');
    _emailController = TextEditingController(text: pg?.email ?? '');
    _addressController = TextEditingController(text: pg?.address ?? '');
    _latController = TextEditingController(
      text: pg?.location?.latitude?.toString() ?? '',
    );
    _lngController = TextEditingController(
      text: pg?.location?.longitude?.toString() ?? '',
    );
    _minRentController = TextEditingController(
      text: pg != null ? pg.rent.minimum.toString() : '',
    );
    _maxRentController = TextEditingController(
      text: pg != null ? pg.rent.maximum.toString() : '',
    );

    _genderType = pg?.genderType ?? 'boys';
    _roomType = pg?.roomType ?? 'AC';
    _food = pg?.food ?? 'with_food';
    _sharing = Set<int>.from(pg?.sharing ?? const <int>[1, 2]);
    _features = Set<String>.from(pg?.features ?? const <String>['Wi-Fi']);
    _existingPhotoPaths = List<String>.from(pg?.photos ?? const <String>[]);
    _isActive = pg?.isActive ?? true;
  }

  @override
  void dispose() {
    _pgNameController.dispose();
    _contactController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _minRentController.dispose();
    _maxRentController.dispose();
    _customFeatureController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final ImagePicker picker = widget.imagePicker ?? ImagePicker();
    final List<XFile> picked = await picker.pickMultiImage(
      imageQuality: 85,
      maxWidth: 1600,
    );

    if (picked.isEmpty || !mounted) return;

    final int remainingSlots =
        10 - (_existingPhotoPaths.length + _selectedLocalPhotos.length);
    if (remainingSlots <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 10 photos allowed per listing')),
      );
      return;
    }

    final List<_SelectedLocalPhoto> loaded = <_SelectedLocalPhoto>[];
    for (final XFile file in picked.take(remainingSlots)) {
      final Uint8List bytes = await file.readAsBytes();
      loaded.add(_SelectedLocalPhoto(file: file, bytes: bytes));
    }

    if (!mounted) return;
    setState(() {
      _selectedLocalPhotos.addAll(loaded);
    });
  }

  void _addCustomFeature() {
    final String value = _customFeatureController.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _features.add(value);
      _customFeatureController.clear();
    });
  }

  Future<void> _submit() async {
    final OwnerPgProvider ownerProvider = context.read<OwnerPgProvider>();
    if (ownerProvider.isSubmitting) return;
    ownerProvider.clearErrors();
    setState(() => _formError = null);

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_sharing.isEmpty) {
      setState(() => _formError = 'Select at least one sharing option.');
      return;
    }

    final int minRent = int.parse(_minRentController.text.trim());
    final int maxRent = int.parse(_maxRentController.text.trim());
    if (maxRent < minRent) {
      setState(
        () => _formError =
            'Maximum rent must be greater than or equal to minimum rent.',
      );
      return;
    }

    final double? lat = _latController.text.trim().isEmpty
        ? null
        : double.tryParse(_latController.text.trim());
    final double? lng = _lngController.text.trim().isEmpty
        ? null
        : double.tryParse(_lngController.text.trim());

    if ((lat != null) != (lng != null)) {
      setState(
        () => _formError = 'Provide both latitude and longitude together.',
      );
      return;
    }

    final List<int> sortedSharing = _sharing.toList()..sort();

    final PgUpsertRequest request = PgUpsertRequest(
      pgName: _pgNameController.text,
      contact: _contactController.text,
      email: _emailController.text,
      address: _addressController.text,
      latitude: lat,
      longitude: lng,
      minimumRent: minRent,
      maximumRent: maxRent,
      genderType: _genderType,
      sharing: sortedSharing,
      roomType: _roomType,
      food: _food,
      features: _features.toList(),
      photos: _existingPhotoPaths,
      isActive: _isActive,
    );

    final List<XFile> newImages =
        _selectedLocalPhotos.map((_SelectedLocalPhoto p) => p.file).toList();

    final bool success = widget.isEditing
        ? await ownerProvider.updatePg(
            pgId: widget.existingPg!.id,
            request: request,
            newImages: newImages,
          )
        : await ownerProvider.createPg(
            request: request,
            newImages: newImages,
          );

    if (!mounted || !success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isEditing
              ? 'PG listing updated successfully'
              : 'PG listing created successfully',
        ),
      ),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final OwnerPgProvider ownerProvider = context.watch<OwnerPgProvider>();
    final String? displayError = _formError ?? ownerProvider.errorMessage;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit PG Listing' : 'Add PG Listing'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (displayError != null) ...<Widget>[
                      ErrorBanner(message: displayError),
                      const SizedBox(height: 16),
                    ],
                    AppTextField(
                      controller: _pgNameController,
                      label: 'PG Name',
                      hintText: 'e.g. Emerald Residency PG',
                      prefixIcon: Icons.apartment_rounded,
                      textInputAction: TextInputAction.next,
                      validator: (String? v) =>
                          FormValidators.fullName(v, label: 'PG name'),
                      serverErrorText: ownerProvider.fieldError('pgName'),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _contactController,
                      label: 'Contact Number',
                      hintText: '10-digit mobile number',
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.indianPhone,
                      serverErrorText: ownerProvider.fieldError('contact'),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _emailController,
                      label: 'Email (Optional)',
                      hintText: 'contact@yourpg.com',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: (String? value) {
                        if (value == null || value.trim().isEmpty) return null;
                        return FormValidators.email(value);
                      },
                      serverErrorText: ownerProvider.fieldError('email'),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _addressController,
                      label: 'Full Address',
                      hintText: 'Street, locality, landmark, city',
                      prefixIcon: Icons.location_on_outlined,
                      maxLines: 2,
                      textInputAction: TextInputAction.next,
                      validator: (String? v) {
                        final String? req =
                            FormValidators.requiredField(v, 'Address');
                        if (req != null) return req;
                        if (v!.trim().length < 5) {
                          return 'Address must be at least 5 characters long';
                        }
                        return null;
                      },
                      serverErrorText: ownerProvider.fieldError('address'),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AppTextField(
                            controller: _latController,
                            label: 'Latitude',
                            hintText: 'e.g. 12.9352',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            textInputAction: TextInputAction.next,
                            validator: (String? v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final double? n = double.tryParse(v.trim());
                              if (n == null || n < -90 || n > 90) {
                                return '-90 to 90';
                              }
                              return null;
                            },
                            serverErrorText:
                                ownerProvider.fieldError('location.latitude'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            controller: _lngController,
                            label: 'Longitude',
                            hintText: 'e.g. 77.6245',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            textInputAction: TextInputAction.next,
                            validator: (String? v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final double? n = double.tryParse(v.trim());
                              if (n == null || n < -180 || n > 180) {
                                return '-180 to 180';
                              }
                              return null;
                            },
                            serverErrorText:
                                ownerProvider.fieldError('location.longitude'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AppTextField(
                            controller: _minRentController,
                            label: 'Minimum Rent (₹)',
                            hintText: 'e.g. 7000',
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            validator: (String? v) {
                              final String? req = FormValidators.requiredField(
                                v,
                                'Minimum rent',
                              );
                              if (req != null) return req;
                              final int? n = int.tryParse(v!.trim());
                              if (n == null || n < 0) {
                                return 'Enter valid amount';
                              }
                              return null;
                            },
                            serverErrorText:
                                ownerProvider.fieldError('rent.minimum'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            controller: _maxRentController,
                            label: 'Maximum Rent (₹)',
                            hintText: 'e.g. 14000',
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            validator: (String? v) {
                              final String? req = FormValidators.requiredField(
                                v,
                                'Maximum rent',
                              );
                              if (req != null) return req;
                              final int? n = int.tryParse(v!.trim());
                              if (n == null || n < 0) {
                                return 'Enter valid amount';
                              }
                              return null;
                            },
                            serverErrorText:
                                ownerProvider.fieldError('rent.maximum'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _SectionTitle('Gender Type'),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        _singleChoice('Boys', 'boys', _genderType, (String v) {
                          setState(() => _genderType = v);
                        }),
                        _singleChoice('Girls', 'girls', _genderType,
                            (String v) {
                          setState(() => _genderType = v);
                        }),
                        _singleChoice('Unisex', 'unisex', _genderType,
                            (String v) {
                          setState(() => _genderType = v);
                        }),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _SectionTitle('Sharing Options'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <int>[1, 2, 3, 4, 5].map((int n) {
                        final bool selected = _sharing.contains(n);
                        return FilterChip(
                          label: Text('$n Sharing'),
                          selected: selected,
                          onSelected: (bool isSelected) {
                            setState(() {
                              if (isSelected) {
                                _sharing.add(n);
                              } else {
                                _sharing.remove(n);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    _SectionTitle('Room Type'),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        _singleChoice('AC', 'AC', _roomType, (String v) {
                          setState(() => _roomType = v);
                        }),
                        _singleChoice('Non-AC', 'Non-AC', _roomType,
                            (String v) {
                          setState(() => _roomType = v);
                        }),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _SectionTitle('Food Availability'),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        _singleChoice('With food', 'with_food', _food,
                            (String v) {
                          setState(() => _food = v);
                        }),
                        _singleChoice('Without food', 'without_food', _food,
                            (String v) {
                          setState(() => _food = v);
                        }),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _SectionTitle('Features & Amenities'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <String>{
                        ..._presetFeatures,
                        ..._features,
                      }.map((String feature) {
                        final bool selected = _features.contains(feature);
                        return FilterChip(
                          label: Text(feature),
                          selected: selected,
                          onSelected: (bool isSelected) {
                            setState(() {
                              if (isSelected) {
                                _features.add(feature);
                              } else {
                                _features.remove(feature);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _customFeatureController,
                            decoration: const InputDecoration(
                              hintText: 'Add custom feature (e.g. Study Table)',
                            ),
                            onSubmitted: (_) => _addCustomFeature(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Add feature',
                          onPressed: _addCustomFeature,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Listing Active'),
                      subtitle: const Text(
                        'Active listings are visible to PG seekers',
                      ),
                      value: _isActive,
                      onChanged: (bool value) =>
                          setState(() => _isActive = value),
                    ),
                    const SizedBox(height: 12),
                    _SectionTitle('PG Photos'),
                    OutlinedButton.icon(
                      onPressed: ownerProvider.isSubmitting ? null : _pickPhotos,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Select Multiple Photos'),
                    ),
                    if (_existingPhotoPaths.isNotEmpty ||
                        _selectedLocalPhotos.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: <Widget>[
                          for (int i = 0; i < _existingPhotoPaths.length; i++)
                            _PhotoPreviewTile(
                              child: Image.network(
                                AppConfig.resolveMediaUrl(
                                  _existingPhotoPaths[i],
                                ),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.broken_image_outlined,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              onRemove: () {
                                setState(() => _existingPhotoPaths.removeAt(i));
                              },
                            ),
                          for (int i = 0; i < _selectedLocalPhotos.length; i++)
                            _PhotoPreviewTile(
                              child: Image.memory(
                                _selectedLocalPhotos[i].bytes,
                                fit: BoxFit.cover,
                              ),
                              onRemove: () {
                                setState(
                                  () => _selectedLocalPhotos.removeAt(i),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 28),
                    PrimaryButton(
                      label: widget.isEditing
                          ? 'Update PG Listing'
                          : 'Publish PG Listing',
                      isLoading: ownerProvider.isSubmitting,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _singleChoice(
    String label,
    String value,
    String current,
    ValueChanged<String> onPick,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: current == value,
      onSelected: (_) => onPick(value),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}

class _PhotoPreviewTile extends StatelessWidget {
  const _PhotoPreviewTile({
    required this.child,
    required this.onRemove,
  });

  final Widget child;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              color: AppTheme.softTeal,
              child: child,
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: InkWell(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

