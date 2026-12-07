import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tesseract_ocr/flutter_tesseract_ocr.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../models/parking_record.dart';
import '../theme/app_theme.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.onSave, required this.todayCount});
  final Future<void> Function(ParkingRecord) onSave;
  final int todayCount;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _plate = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _imagePicker = ImagePicker();
  String _vehicleType = 'Car';
  bool _saving = false;
  bool _photoScanning = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverLostPhoto());
  }

  @override
  void dispose() {
    _plate.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _scanPhoto(ImageSource source) async {
    if (_photoScanning) return;
    setState(() => _photoScanning = true);
    try {
      final photo = await _imagePicker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 90,
        maxWidth: 2400,
        maxHeight: 1800,
      );
      if (photo == null || !mounted) return;
      await _recognizePhoto(photo);
    } on PlatformException catch (error, stackTrace) {
      debugPrint(
        'Photo picker failed (${error.code}): ${error.message}\n$stackTrace',
      );
      _showScanMessage(
        error.code.toLowerCase().contains('permission') ||
                error.code.toLowerCase().contains('denied')
            ? 'Camera or photo access was denied. Allow access in Android Settings, then try again.'
            : 'Could not capture or select the photo (${error.code}). Try again or choose a saved picture.',
      );
    } catch (error, stackTrace) {
      debugPrint('Photo selection failed: $error\n$stackTrace');
      _showScanMessage('Could not select the photo. Please try again.');
    } finally {
      if (mounted) setState(() => _photoScanning = false);
    }
  }

  Future<void> _recoverLostPhoto() async {
    if (!Platform.isAndroid || !mounted || _photoScanning) return;
    try {
      final response = await _imagePicker.retrieveLostData();
      if (!mounted || response.isEmpty) return;
      final photo =
          response.file ??
          (response.files != null && response.files!.isNotEmpty
              ? response.files!.last
              : null);
      if (photo == null) {
        _showScanMessage(
          response.exception == null
              ? 'The captured photo could not be restored. Please take it again.'
              : 'The photo could not be restored (${response.exception!.code}). Please take it again.',
        );
        return;
      }
      setState(() => _photoScanning = true);
      await _recognizePhoto(photo);
    } catch (error, stackTrace) {
      debugPrint('Recovering captured photo failed: $error\n$stackTrace');
      _showScanMessage(
        'Could not restore the captured photo. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _photoScanning = false);
    }
  }

  Future<void> _recognizePhoto(XFile photo) async {
    File? localPhoto;
    try {
      final source = File(photo.path);
      if (!await source.exists()) {
        throw const FileSystemException('The selected photo file is missing.');
      }
      final tempDirectory = await getTemporaryDirectory();
      final extensionIndex = photo.path.lastIndexOf('.');
      final extension = extensionIndex < 0
          ? '.jpg'
          : photo.path.substring(extensionIndex);
      localPhoto = await source.copy(
        '${tempDirectory.path}${Platform.pathSeparator}'
        'parking_plate_${DateTime.now().millisecondsSinceEpoch}$extension',
      );
      final stopwatch = Stopwatch()..start();
      final recognitionImages = await _prepareOcrImages(localPhoto);
      final recognizedCandidates = <String>[];
      for (var i = 0; i < recognitionImages.length; i++) {
        final result = await FlutterTesseractOcr.extractText(
          recognitionImages[i].path,
          language: 'eng',
          args: {
            // Sparse-text mode works better when the plate is not centered;
            // single-line modes help when the plate fills most of the photo.
            'psm': i == 0 ? '11' : (i == 1 ? '7' : '13'),
            'preserve_interword_spaces': '1',
            'user_defined_dpi': '300',
            'tessedit_char_whitelist': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789',
          },
        );
        final cleaned = result.trim().replaceAll(RegExp(r'\s+'), ' ');
        debugPrint(
          'Plate OCR pass ${i + 1}: '
          '${cleaned.isEmpty ? 'no text' : '${cleaned.length} characters'}',
        );
        if (cleaned.isNotEmpty) recognizedCandidates.add(cleaned);
        // Stop once a complete Indian plate-shaped value is recognized. The
        // remaining OCR modes are fallback passes for harder photos.
        if (_findPlateText(cleaned) != null) break;
      }
      stopwatch.stop();
      final recognizedText = _selectPlateText(recognizedCandidates);
      debugPrint('Plate OCR finished in ${stopwatch.elapsedMilliseconds} ms');
      if (recognizedText.isEmpty) {
        _showScanMessage(
          'No text was readable. Take a closer, sharper photo of the number plate and try again.',
        );
        return;
      }
      if (!mounted) return;
      _plate.value = TextEditingValue(
        text: recognizedText,
        selection: TextSelection.collapsed(offset: recognizedText.length),
      );
      _showScanMessage('Plate text added: $recognizedText');
    } catch (error, stackTrace) {
      debugPrint('Image OCR failed: $error\n$stackTrace');
      final details = error is PlatformException
          ? '${error.code}: ${error.message ?? 'OCR error'}'
          : error.runtimeType.toString();
      _showScanMessage(
        'Text recognition failed ($details). Try a clear JPG or PNG photo with the full plate visible.',
      );
    } finally {
      try {
        for (final image
            in localPhoto == null
                ? const <File>[]
                : await _listOcrImages(localPhoto)) {
          if (await image.exists()) await image.delete();
        }
        if (localPhoto != null && await localPhoto.exists()) {
          await localPhoto.delete();
        }
      } catch (_) {
        // Temporary cleanup should not hide a successful OCR result.
      }
    }
  }

  Future<List<File>> _prepareOcrImages(File source) async {
    final bytes = await source.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return [source];
    final oriented = img.bakeOrientation(decoded);
    final scale = oriented.width < 1800 ? 1800 / oriented.width : 1.0;
    final enlarged = scale > 1
        ? img.copyResize(oriented, width: 1800)
        : oriented;
    final enhanced = img.grayscale(enlarged.clone());
    img.contrast(enhanced, contrast: 145);
    final directory = source.parent;
    final enhancedPath =
        '${directory.path}${Platform.pathSeparator}plate_ocr_enhanced.png';
    final originalPath =
        '${directory.path}${Platform.pathSeparator}plate_ocr_original.png';
    await File(enhancedPath).writeAsBytes(img.encodePng(enhanced));
    await File(originalPath).writeAsBytes(img.encodePng(enlarged));
    // Run two segmentation modes on the enhanced image and one on the
    // original-color image; this helps with both small and high-glare plates.
    return [File(enhancedPath), File(enhancedPath), File(originalPath)];
  }

  Future<List<File>> _listOcrImages(File source) async => [
    File(
      '${source.parent.path}${Platform.pathSeparator}plate_ocr_enhanced.png',
    ),
    File(
      '${source.parent.path}${Platform.pathSeparator}plate_ocr_original.png',
    ),
  ];

  String _selectPlateText(List<String> candidates) {
    if (candidates.isEmpty) return '';
    // Indian registration formats vary, so rank a plate-shaped candidate
    // first and use the clearest OCR line as a fallback for other formats.
    for (final candidate in candidates) {
      final plate = _findPlateText(candidate);
      if (plate != null) return plate;
    }
    return candidates.reduce((a, b) => a.length >= b.length ? a : b);
  }

  String? _findPlateText(String candidate) {
    final compact = candidate.toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]'),
      '',
    );
    final match = RegExp(r'[A-Z]{2}[0-9]{1,2}[A-Z]{1,3}[0-9]{3,4}')
        .firstMatch(compact);
    return match?.group(0);
  }

  void _showScanMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (_plate.text.trim().isEmpty ||
        _name.text.trim().isEmpty ||
        _phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter the plate number, customer name and mobile number.',
          ),
        ),
      );
      return;
    }
    if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid mobile number.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.onSave(
        ParkingRecord(
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          plate: _plate.text.trim().toUpperCase(),
          vehicleType: _vehicleType,
          time: DateTime.now(),
        ),
      );
      _plate.clear();
      _name.clear();
      _phone.clear();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Parking entry saved.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Text(
        'Scan vehicle',
        style: TextStyle(
          color: navy,
          fontSize: 25,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        'Scan the number plate, then enter customer details.',
        style: TextStyle(color: navy.withValues(alpha: .6)),
      ),
      const SizedBox(height: 18),
      Card(
        color: navy,
        child: ListTile(
          leading: const Icon(Icons.local_parking, color: yellow),
          title: const Text(
            "TODAY'S CHECK-INS",
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: const Text(
            'Vehicles recorded',
            style: TextStyle(color: Colors.white),
          ),
          trailing: Text(
            '${widget.todayCount}',
            style: const TextStyle(
              color: yellow,
              fontSize: 27,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
      const SizedBox(height: 18),
      _fieldLabel('VEHICLE NUMBER PLATE'),
      TextField(
        controller: _plate,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          hintText: 'e.g. KA01AB1234',
          prefixIcon: const Icon(Icons.directions_car_outlined),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_photoScanning)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else ...[
                IconButton(
                  onPressed: () => _scanPhoto(ImageSource.camera),
                  tooltip: 'Take a photo of the plate',
                  icon: const Icon(Icons.camera_alt_outlined, color: blue),
                ),
                IconButton(
                  onPressed: () => _scanPhoto(ImageSource.gallery),
                  tooltip: 'Upload a plate photo',
                  icon: const Icon(Icons.photo_library_outlined, color: blue),
                ),
              ],
            ],
          ),
        ),
      ),
      const Padding(
        padding: EdgeInsets.only(left: 4, top: 6),
        child: Text(
          'Use the camera to take a photo or the image icon to upload one. The detected plate fills this field.',
          style: TextStyle(color: Colors.black54, fontSize: 11),
        ),
      ),
      const SizedBox(height: 15),
      _fieldLabel('VEHICLE TYPE'),
      Wrap(
        spacing: 8,
        children: [
          _vehicleTypeChip('Car', Icons.directions_car_outlined),
          _vehicleTypeChip('Bike', Icons.two_wheeler_outlined),
          _vehicleTypeChip('Bus', Icons.directions_bus_outlined),
        ],
      ),
      const SizedBox(height: 15),
      _fieldLabel('CUSTOMER NAME'),
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          hintText: 'Enter full name',
          prefixIcon: Icon(Icons.person_outline),
        ),
      ),
      const SizedBox(height: 15),
      _fieldLabel('MOBILE NUMBER'),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+ -]')),
        ],
        decoration: const InputDecoration(
          hintText: 'Enter mobile number',
          prefixIcon: Icon(Icons.phone_outlined),
        ),
      ),
      const SizedBox(height: 22),
      SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: navy),
                )
              : const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Saving...' : 'Save parking entry'),
          style: FilledButton.styleFrom(
            backgroundColor: yellow,
            foregroundColor: navy,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: Text(
          'Date and time are recorded automatically.',
          style: TextStyle(color: navy.withValues(alpha: .55), fontSize: 12),
        ),
      ),
    ],
  );

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: TextStyle(
        color: navy.withValues(alpha: .65),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: .7,
      ),
    ),
  );

  Widget _vehicleTypeChip(String type, IconData icon) => ChoiceChip(
    avatar: Icon(icon, size: 18),
    label: Text(type),
    selected: _vehicleType == type,
    selectedColor: yellow.withValues(alpha: .65),
    onSelected: (_) => setState(() => _vehicleType = type),
  );
}
