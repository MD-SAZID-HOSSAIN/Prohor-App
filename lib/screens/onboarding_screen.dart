import 'package:adhan_dart/adhan_dart.dart';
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

const districtTimeZone = 'Asia/Dhaka';
const customLocationName = 'Custom location';

/// Location, method and madhab. Shown on the first run, and afterwards as the
/// Settings tab.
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

  Future<void> _save() async {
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
      if (district == null) return;
      name = district.name;
      latitude = district.latitude;
      longitude = district.longitude;
      timeZone = districtTimeZone;
    } else {
      if (!_formKey.currentState!.validate()) return;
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
        adjustments: _adjustments,
        adhanEnabled: _adhanEnabled,
      ),
    );
    // On the first run the app switches to Home by itself.
    if (firstRun) {
      await scheduler.requestPermissions();
    } else {
      messenger.showSnackBar(const SnackBar(content: Text('Saved')));
    }
  }

  /// Past 60 degrees the sun may not rise or set, so those are refused.
  String? _validate(String? text, double limit) {
    final value = double.tryParse(text?.trim() ?? '');
    if (value == null || value.abs() > limit) {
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
    return Scaffold(
      appBar: AppBar(title: Text(_current == null ? 'Set up' : 'Settings')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Location', style: heading),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('District')),
                ButtonSegment(value: false, label: Text('Lat & long')),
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
            const SizedBox(height: 24),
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
            const SizedBox(height: 24),
            Text('Asr time (madhab)', style: heading),
            const SizedBox(height: 8),
            SegmentedButton<Madhab>(
              segments: const [
                ButtonSegment(value: Madhab.hanafi, label: Text('Hanafi')),
                ButtonSegment(value: Madhab.shafi, label: Text('Shafi')),
              ],
              selected: {_madhab},
              onSelectionChanged: (choice) =>
                  setState(() => _madhab = choice.single),
            ),
            const SizedBox(height: 16),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Adjust minutes', style: heading),
              subtitle: Text(describeAdjustments(_adjustments)),
              children: [
                for (final slot in adjustableSlots) _adjustmentRow(slot),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Play adhan'),
              subtitle: const Text('Off shows a silent message instead'),
              value: _adhanEnabled,
              onChanged: (on) => setState(() => _adhanEnabled = on),
            ),
            const SizedBox(height: 16),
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
              const TestAdhanButton(),
              const Divider(height: 32),
              const BackupSection(),
            ],
          ],
        ),
      ),
    );
  }
}
