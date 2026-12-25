import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/districts.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../services/adhan_scheduler.dart';
import '../services/prayer_times.dart';
import '../widgets/adhan_status.dart';
import '../widgets/backup_section.dart';
import '../widgets/common.dart';

const districtTimeZone = 'Asia/Dhaka';
const customLocationName = 'Custom location';

/// Location, method and madhab. Shown on the first run, and afterwards as the
/// Settings page.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.phoneTimeZone});

  /// Used for a typed-in position, which may be outside Bangladesh.
  final String phoneTimeZone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static final _districtByName = {
    for (final d in districts) d.name.toLowerCase(): d,
  };

  final _formKey = GlobalKey<FormState>();
  final _district = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();

  late final AppSettings? _current = context.read<AppState>().settings;
  late bool _useDistrict;
  late CalculationMethod _method;
  late Madhab _madhab;
  late bool _adhanEnabled = _current?.adhanEnabled ?? true;
  late final Map<PrayerSlot, int> _adjustments = {
    ..._current?.adjustments ?? islamicFoundationMargins,
  };
  String? _districtError;

  static const _maxAdjustment = 30;

  void _adjust(PrayerSlot slot, int step) {
    final minutes = ((_adjustments[slot] ?? 0) + step).clamp(
      -_maxAdjustment,
      _maxAdjustment,
    );
    setState(() {
      if (minutes == 0) {
        _adjustments.remove(slot);
      } else {
        _adjustments[slot] = minutes;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final current = _current;
    _useDistrict =
        current == null || current.locationName != customLocationName;
    _district.text = current != null && _useDistrict
        ? current.locationName
        : 'Dhaka';
    if (current != null && !_useDistrict) {
      _latitude.text = '${current.latitude}';
      _longitude.text = '${current.longitude}';
    }
    _method = current?.method ?? CalculationMethod.karachi;
    _madhab = current?.madhab ?? Madhab.hanafi;
  }

  @override
  void dispose() {
    _district.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  /// The saved zone is kept unless the typed position changes.
  String _zoneFor(double latitude, double longitude) {
    final current = context.read<AppState>().settings;
    final samePlace =
        current != null &&
        current.latitude == latitude &&
        current.longitude == longitude;
    return samePlace ? current.timeZone : widget.phoneTimeZone;
  }

  /// Whether the form differs from what is saved. The adhan switch is not
  /// looked at, as it is saved at once.
  bool _changed(AppSettings saved) {
    final place = _useDistrict
        ? _district.text.trim().toLowerCase() !=
              saved.locationName.toLowerCase()
        : saved.locationName != customLocationName ||
              double.tryParse(_latitude.text.trim()) != saved.latitude ||
              double.tryParse(_longitude.text.trim()) != saved.longitude;
    return place ||
        _method != saved.method ||
        _madhab != saved.madhab ||
        !mapEquals(_adjustments, saved.adjustments);
  }

  /// Back from Settings: asks before what was changed is lost.
  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    final saved = context.read<AppState>().settings;
    if (saved == null || !_changed(saved)) return navigator.pop();
    final keep = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save your changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Discard'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (keep == null || !mounted) return;
    // A form that cannot be saved stays open, showing what is wrong.
    if (keep && !await _save()) return;
    navigator.pop();
  }

  /// The adhan switch works at once on the Settings page, as a switch does.
  void _setAdhan(bool on) {
    setState(() => _adhanEnabled = on);
    final state = context.read<AppState>();
    final saved = state.settings;
    if (_current != null && saved != null) {
      unawaited(state.save(saved.copyWith(adhanEnabled: on)));
    }
  }

  /// False if the form has something to put right.
  Future<bool> _save() async {
    final String name;
    final double latitude;
    final double longitude;
    final String timeZone;

    if (_useDistrict) {
      // The text field is the source of truth: typing without picking an
      // entry must not silently keep the old district.
      final district = _districtByName[_district.text.trim().toLowerCase()];
      setState(() {
        _districtError = district == null
            ? 'Pick a district from the list'
            : null;
      });
      if (district == null) {
        // The box, and the error under it, may be scrolled out of view.
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Check the district')));
        return false;
      }
      name = district.name;
      latitude = district.latitude;
      longitude = district.longitude;
      timeZone = districtTimeZone;
    } else {
      // The form marks the fields that are on screen, and checks only those,
      // so the values are checked here as well.
      final shown = _formKey.currentState!.validate();
      if (!shown ||
          _validate(_latitude.text, 60) != null ||
          _validate(_longitude.text, 180) != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Check the latitude and longitude')),
        );
        return false;
      }
      name = customLocationName;
      latitude = double.parse(_latitude.text.trim());
      longitude = double.parse(_longitude.text.trim());
      timeZone = _zoneFor(latitude, longitude);
    }

    final messenger = ScaffoldMessenger.of(context);
    final scheduler = context.read<AdhanScheduler>();
    final state = context.read<AppState>();
    final firstRun = state.settings == null;
    await state.save(
      AppSettings(
        locationName: name,
        latitude: latitude,
        longitude: longitude,
        timeZone: timeZone,
        method: _method,
        madhab: _madhab,
        // A copy: the form goes on changing its own.
        adjustments: {..._adjustments},
        adhanEnabled: _adhanEnabled,
      ),
    );
    // On the first run the app switches to Home by itself.
    if (firstRun) {
      await scheduler.requestPermissions();
    } else {
      messenger.showSnackBar(const SnackBar(content: Text('Saved')));
    }
    return true;
  }

  /// Past 60 degrees the sun may not rise or set, so those are refused.
  String? _validate(String? text, double limit) {
    final value = double.tryParse(text?.trim() ?? '');
    // 'NaN' parses, and no comparison with it is true.
    if (value == null || !value.isFinite || value.abs() > limit) {
      return 'Enter a number from -${limit.toInt()} to ${limit.toInt()}';
    }
    return null;
  }

  Widget _coordinateField(
    TextEditingController controller,
    String label,
    double limit,
  ) => TextFormField(
    controller: controller,
    decoration: InputDecoration(labelText: label),
    keyboardType: const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    validator: (text) => _validate(text, limit),
  );

  Widget _adjustmentRow(PrayerSlot slot) {
    final name = prayerName(slot);
    return Row(
      children: [
        Expanded(child: Text(name)),
        IconButton(
          tooltip: '$name one minute earlier',
          icon: const Icon(Icons.remove),
          onPressed: () => _adjust(slot, -1),
        ),
        SizedBox(
          width: 48,
          child: Text(
            signedMinutes(_adjustments[slot] ?? 0),
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          tooltip: '$name one minute later',
          icon: const Icon(Icons.add),
          onPressed: () => _adjust(slot, 1),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    final theme = Theme.of(context);
    const inside = EdgeInsets.fromLTRB(16, 4, 16, 12);
    final page = Scaffold(
      appBar: AppBar(title: Text(_current == null ? 'Set up' : 'Settings')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            if (_current == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        Icons.mosque,
                        size: 40,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Assalamu alaikum',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text('Choose where you are to see prayer times.'),
                  ],
                ),
              ),
            // On the first run the app simply follows the phone.
            if (_current != null) const _Appearance(),
            SectionCard(
              title: 'Location',
              icon: Icons.location_on_outlined,
              children: [
                Padding(
                  padding: inside,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('District')),
                          ButtonSegment(
                            value: false,
                            label: Text('Lat & long'),
                          ),
                        ],
                        selected: {_useDistrict},
                        onSelectionChanged: (choice) =>
                            setState(() => _useDistrict = choice.single),
                      ),
                      const SizedBox(height: 16),
                      if (_useDistrict)
                        DropdownMenu<District>(
                          controller: _district,
                          label: const Text('District'),
                          errorText: _districtError,
                          enableFilter: true,
                          requestFocusOnTap: true,
                          expandedInsets: EdgeInsets.zero,
                          menuHeight: 320,
                          dropdownMenuEntries: [
                            for (final d in districts)
                              DropdownMenuEntry(value: d, label: d.name),
                          ],
                        )
                      else ...[
                        _coordinateField(_latitude, 'Latitude', 60),
                        _coordinateField(_longitude, 'Longitude', 180),
                        const SizedBox(height: 8),
                        Text('Times are shown in ${widget.phoneTimeZone}.'),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            SectionCard(
              title: 'Prayer times',
              icon: Icons.schedule,
              children: [
                Padding(
                  padding: inside,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Calculation method', style: heading),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<CalculationMethod>(
                        initialValue: _method,
                        isExpanded: true,
                        items: [
                          for (final method in offeredMethods)
                            DropdownMenuItem(
                              value: method,
                              child: Text(
                                method.displayName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (method) => _method = method ?? _method,
                      ),
                      const SizedBox(height: 16),
                      Text('Asr time (madhab)', style: heading),
                      const SizedBox(height: 8),
                      SegmentedButton<Madhab>(
                        segments: const [
                          ButtonSegment(
                            value: Madhab.hanafi,
                            label: Text('Hanafi'),
                          ),
                          ButtonSegment(
                            value: Madhab.shafi,
                            label: Text('Shafi'),
                          ),
                        ],
                        selected: {_madhab},
                        onSelectionChanged: (choice) =>
                            setState(() => _madhab = choice.single),
                      ),
                      const SizedBox(height: 8),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text('Adjust minutes', style: heading),
                        subtitle: Text(describeAdjustments(_adjustments)),
                        children: [
                          for (final slot in adjustableSlots)
                            _adjustmentRow(slot),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SectionCard(
              title: 'Adhan',
              icon: Icons.volume_up_outlined,
              children: [
                Padding(
                  padding: inside,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Play adhan'),
                        subtitle: const Text(
                          'Off shows a silent message instead',
                        ),
                        value: _adhanEnabled,
                        onChanged: _setAdhan,
                      ),
                      if (_current != null) const TestAdhanButton(),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_current == null) ...[
              const Text(
                'Next, Android asks to allow notifications (needed to play '
                'adhan) and to skip battery optimization (so adhan is not '
                'delayed).',
              ),
              const SizedBox(height: 16),
            ],
            FilledButton(onPressed: _save, child: const Text('Save')),
            if (_current != null) ...[
              const SizedBox(height: 16),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: BackupSection(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    // The first run is the app's first page: there is nothing to go back to.
    return PopScope(
      canPop: _current == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: page,
    );
  }
}

/// Light, dark or as the phone is set. A choice applies at once.
class _Appearance extends StatelessWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return SectionCard(
      title: 'Appearance',
      icon: Icons.palette_outlined,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: ValueListenableBuilder(
            valueListenable: state.themeMode,
            builder: (context, mode, _) => SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.phone_android),
                  label: Text('Phone'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (choice) =>
                  unawaited(state.setThemeMode(choice.single)),
            ),
          ),
        ),
      ],
    );
  }
}
