import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:provider/provider.dart';
import '../../models/diary_entry.dart';
import '../../services/location_service.dart';
import '../../services/media_service.dart';
import '../../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/diary_entry_tile.dart';
import '../widgets/diary_image.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final LocationService _location = LocationService();
  final MediaService _media = MediaService();
  final TextEditingController _captionController = TextEditingController();

  late final StorageService _storage;
  late final List<DiaryEntry> _entries;

  String? _imagePath;
  DateTime? _photoTime;
  Position? _position;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _storage = context.read<StorageService>();
    _entries = _storage.loadDiary();
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }


  void _snack(String text, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> _showSettingsDialog({
    required String title,
    required String message,
    required String buttonLabel,
    required Future<bool> Function() onOpen,
  }) async {
    final open = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
    if (open == true) await onOpen();
  }


  Future<void> _pickImage(ImageSource source) async {
    if (source == ImageSource.camera) {
      final access = await _media.ensureCameraAccess();
      if (!mounted) return;
      if (access == CameraAccess.denied) {
        _snack('Camera permission is required to take photos.');
        return;
      }
      if (access == CameraAccess.permanentlyDenied) {
        await _showSettingsDialog(
          title: 'Camera access blocked',
          message: 'Camera permission was denied permanently. '
              'Open app settings and allow the camera to take photos.',
          buttonLabel: 'Open settings',
          onOpen: _media.openAppSettings,
        );
        return;
      }
    }

    try {
      final file = await _media.pickImage(source);
      if (file == null || !mounted) return;
      setState(() {
        _imagePath = file.path;
        _photoTime = DateTime.now();
        _position = null;
      });
      if (source == ImageSource.camera) _fetchLocation();
    } catch (_) {
      if (!mounted) return;
      _snack('Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'}.');
    }
  }


  Future<void> _fetchLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final position = await _location.getCurrentPosition();
      if (!mounted) return;
      setState(() => _position = position);
    } on LocationException catch (e) {
      if (!mounted) return;
      await _handleLocationError(e);
    } on TimeoutException {
      if (!mounted) return;
      _snack('GPS signal timed out. Try again outdoors.');
    } catch (_) {
      if (!mounted) return;
      _snack('Could not read the location.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _handleLocationError(LocationException e) async {
    switch (e.reason) {
      case LocationFailure.serviceDisabled:
        await _showSettingsDialog(
          title: 'GPS is turned off',
          message: 'Please enable location services on your device to '
              'geotag your photos.',
          buttonLabel: 'Open location settings',
          onOpen: _location.openLocationSettings,
        );
        break;
      case LocationFailure.denied:
        _snack(
          'Location permission denied.',
          action: SnackBarAction(label: 'RETRY', onPressed: _fetchLocation),
        );
        break;
      case LocationFailure.deniedForever:
        await _showSettingsDialog(
          title: 'Location access blocked',
          message: 'Location permission was denied permanently. '
              'Open app settings and allow location access.',
          buttonLabel: 'Open app settings',
          onOpen: _location.openAppSettings,
        );
        break;
    }
  }


  Future<void> _saveEntry() async {
    final path = _imagePath;
    if (path == null) {
      _snack('Take or pick a photo first.');
      return;
    }
    final caption = _captionController.text.trim();
    final entry = DiaryEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      imagePath: path,
      timestamp: _photoTime ?? DateTime.now(),
      latitude: _position?.latitude,
      longitude: _position?.longitude,
      accuracy: _position?.accuracy,
      caption: caption.isEmpty ? 'Untitled moment' : caption,
    );
    final hadLocation = entry.hasLocation;

    setState(() {
      _entries.insert(0, entry);
      _imagePath = null;
      _photoTime = null;
      _position = null;
      _captionController.clear();
    });
    FocusScope.of(context).unfocus();
    await _storage.saveDiary(_entries);

    if (!mounted) return;
    _snack(hadLocation
        ? 'Entry saved to diary.'
        : 'Entry saved without GPS location.');
  }

  Future<void> _deleteEntry(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _storage.saveDiary(_entries);
  }


  Widget _buildPreview() {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: _imagePath == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.photo_camera_outlined,
                        size: 56, color: AppColors.muted),
                    SizedBox(height: 8),
                    Text('No photo selected',
                        style: TextStyle(color: AppColors.muted)),
                  ],
                )
              : DiaryImage(path: _imagePath!),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard() {
    final p = _position;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          _infoRow(Icons.place_outlined, 'Latitude',
              p == null ? '—' : p.latitude.toStringAsFixed(6)),
          _infoRow(Icons.place_outlined, 'Longitude',
              p == null ? '—' : p.longitude.toStringAsFixed(6)),
          _infoRow(Icons.terrain_rounded, 'Altitude',
              p == null ? '—' : '${p.altitude.toStringAsFixed(1)} m'),
          _infoRow(Icons.gps_fixed_rounded, 'Accuracy',
              p == null ? '—' : '± ${p.accuracy.toStringAsFixed(1)} m'),
          _infoRow(Icons.access_time_rounded, 'Timestamp',
              _photoTime == null ? '—' : formatTimestamp(_photoTime!)),
        ],
      ),
    );
  }

  Widget _buildSourceButtons() {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return Row(
      children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => _pickImage(ImageSource.camera),
            icon: const Icon(Icons.photo_camera_rounded),
            label: const Text('Take Photo'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: shape,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => _pickImage(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_rounded),
            label: const Text('Pick Gallery'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: shape,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGpsButton() {
    final style = FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    if (_locating) {
      return FilledButton(
        onPressed: null,
        style: style,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 12),
            Text('Getting GPS fix…'),
          ],
        ),
      );
    }
    return FilledButton.icon(
      onPressed: _fetchLocation,
      icon: const Icon(Icons.my_location_rounded),
      label: const Text('Fetch Current GPS Location'),
      style: style,
    );
  }

  Widget _buildCaptionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _captionController,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: 'Caption',
            hintText: 'Campus Quad at Narxoz',
            prefixIcon: const Icon(Icons.edit_note_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _saveEntry,
          icon: const Icon(Icons.save_rounded),
          label: const Text('SAVE ENTRY TO DIARY'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Narxoz Photo Journal')),
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPreview(),
                    const SizedBox(height: 14),
                    _buildInfoCard(),
                    const SizedBox(height: 14),
                    _buildSourceButtons(),
                    const SizedBox(height: 10),
                    _buildGpsButton(),
                    const SizedBox(height: 22),
                    _buildCaptionSection(),
                    const SizedBox(height: 26),
                    Text(
                      'Diary Entries (${_entries.length})',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            if (_entries.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                  child: Text(
                    'No entries yet.\nTake a photo and save your first moment.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, height: 1.4),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final entry = _entries[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DiaryEntryTile(
                          key: ValueKey(entry.id),
                          entry: entry,
                          onDelete: () => _deleteEntry(entry.id),
                        ),
                      );
                    },
                    childCount: _entries.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
