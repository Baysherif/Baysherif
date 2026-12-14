import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'pose_logic.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const SinavApp());
}

class SinavApp extends StatelessWidget {
  const SinavApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Şınav Koçu',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            colorSchemeSeed: const Color(0xFFE63B2E),
            brightness: Brightness.dark,
            useMaterial3: true),
        home: const CoachPage(),
      );
}

class CoachPage extends StatefulWidget {
  const CoachPage({super.key});
  @override
  State<CoachPage> createState() => _CoachPageState();
}

class _CoachPageState extends State<CoachPage> {
  List<CameraDescription> _cameras = [];
  int _camIndex = 0;
  CameraController? _controller;
  final _detector = PoseDetector(
      options: PoseDetectorOptions(
          mode: PoseDetectionMode.stream, model: PoseDetectionModel.base));
  final _counter = RepCounter();
  final _tts = FlutterTts();
  bool _busy = false;
  Pose? _pose;
  Size? _imageSize;
  InputImageRotation _rotation = InputImageRotation.rotation0deg;
  String? _error;
  String _lastSpoken = '';
  DateTime _lastSpeak = DateTime(2000);

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _tts.setLanguage('tr-TR');
    _tts.setSpeechRate(0.55);
    _init();
  }

  Future<void> _init() async {
    try {
      _cameras = await availableCameras();
      final front = _cameras
          .indexWhere((c) => c.lensDirection == CameraLensDirection.front);
      _camIndex = front >= 0 ? front : 0;
      await _startCamera();
    } catch (e) {
      setState(() => _error = 'Kamera açılamadı: $e');
    }
  }

  Future<void> _startCamera() async {
    final old = _controller;
    _controller = null;
    if (old != null) {
      await old.stopImageStream().catchError((_) {});
      await old.dispose();
    }
    final c = CameraController(
      _cameras[_camIndex],
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );
    await c.initialize();
    await c.startImageStream(_onFrame);
    if (!mounted) return;
    setState(() => _controller = c);
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy) return;
    _busy = true;
    try {
      final input = _toInputImage(image);
      if (input == null) return;
      final poses = await _detector.processImage(input);
      final pose = poses.isEmpty ? null : poses.first;
      final ev = _counter.update(pose == null ? null : _sideOf(pose));
      if (ev != null) {
        _say(ev.good ? '${ev.goodCount}' : faultText(ev.fault), force: true);
      } else if (_counter.warning) {
        _say(_counter.message);
      }
      if (mounted) {
        setState(() {
          _pose = pose;
          _imageSize = Size(image.width.toDouble(), image.height.toDouble());
          _rotation = input.metadata!.rotation;
        });
      }
    } catch (_) {
      // tek bir karede hata olursa sonraki kareyle devam et
    } finally {
      _busy = false;
    }
  }

  void _say(String text, {bool force = false}) {
    final now = DateTime.now();
    if (!force &&
        (text == _lastSpoken ||
            now.difference(_lastSpeak) < const Duration(seconds: 3))) {
      return;
    }
    _lastSpoken = text;
    _lastSpeak = now;
    _tts.stop();
    _tts.speak(text);
  }

  Side? _sideOf(Pose p) {
    Pt pt(PoseLandmarkType t) {
      final l = p.landmarks[t];
      return l == null ? const Pt(0, 0, 0) : Pt(l.x, l.y, l.likelihood);
    }

    final left = Side(
        pt(PoseLandmarkType.leftShoulder),
        pt(PoseLandmarkType.leftElbow),
        pt(PoseLandmarkType.leftWrist),
        pt(PoseLandmarkType.leftHip),
        pt(PoseLandmarkType.leftAnkle));
    final right = Side(
        pt(PoseLandmarkType.rightShoulder),
        pt(PoseLandmarkType.rightElbow),
        pt(PoseLandmarkType.rightWrist),
        pt(PoseLandmarkType.rightHip),
        pt(PoseLandmarkType.rightAnkle));
    return RepCounter.pickSide(left, right);
  }

  InputImage? _toInputImage(CameraImage image) {
    final controller = _controller;
    if (controller == null) return null;
    final camera = _cameras[_camIndex];
    final sensor = camera.sensorOrientation;
    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensor);
    } else {
      var comp = _orientations[controller.value.deviceOrientation];
      if (comp == null) return null;
      comp = camera.lensDirection == CameraLensDirection.front
          ? (sensor + comp) % 360
          : (sensor - comp + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(comp);
    }
    if (rotation == null) return null;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _controller?.dispose();
    _detector.close();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (_error != null) {
      return Scaffold(body: Center(child: Text(_error!)));
    }
    if (c == null || !c.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final warn = _counter.warning;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: CameraPreview(
              c,
              child: _pose == null || _imageSize == null
                  ? null
                  : CustomPaint(
                      painter: SkeletonPainter(
                        _pose!,
                        _imageSize!,
                        _rotation,
                        _cameras[_camIndex].lensDirection,
                        warn,
                      ),
                    ),
            ),
          ),
          // Sayaçlar
          Positioned(
            left: 16,
            top: 16,
            child: _Box(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _Count('${_counter.good}', 'Doğru', Colors.greenAccent),
                const SizedBox(width: 20),
                _Count('${_counter.bad}', 'Hatalı', const Color(0xFFFF6B5E)),
              ]),
            ),
          ),
          // Mesaj
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
              decoration: BoxDecoration(
                color: warn ? const Color(0xFFE63B2E) : const Color(0xFF1F8A4C),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                _counter.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
          // Dirsek açısı + düğmeler
          Positioned(
            right: 16,
            top: 16,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              _Box(
                child: Text('Dirsek ${_counter.elbow.round()}°',
                    style: const TextStyle(fontSize: 18, color: Colors.white)),
              ),
              const SizedBox(height: 8),
              Row(children: [
                IconButton.filledTonal(
                  tooltip: 'Sıfırla',
                  icon: const Icon(Icons.restart_alt),
                  onPressed: () => setState(_counter.reset),
                ),
                const SizedBox(width: 8),
                if (_cameras.length > 1)
                  IconButton.filledTonal(
                    tooltip: 'Kamerayı değiştir',
                    icon: const Icon(Icons.cameraswitch),
                    onPressed: () {
                      _camIndex = (_camIndex + 1) % _cameras.length;
                      _startCamera();
                    },
                  ),
              ]),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  final Widget child;
  const _Box({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color: Colors.black54, borderRadius: BorderRadius.circular(14)),
        child: child,
      );
}

class _Count extends StatelessWidget {
  final String value, label;
  final Color color;
  const _Count(this.value, this.label, this.color);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value,
            style: TextStyle(
                fontSize: 48, fontWeight: FontWeight.w900, color: color, height: 1)),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ]);
}

/// İskeleti kamera görüntüsünün üstüne çizer.
class SkeletonPainter extends CustomPainter {
  final Pose pose;
  final Size imageSize;
  final InputImageRotation rotation;
  final CameraLensDirection lens;
  final bool warn;
  SkeletonPainter(this.pose, this.imageSize, this.rotation, this.lens, this.warn);

  double _x(double x, Size s) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
        return x * s.width / (Platform.isIOS ? imageSize.width : imageSize.height);
      case InputImageRotation.rotation270deg:
        return s.width -
            x * s.width / (Platform.isIOS ? imageSize.width : imageSize.height);
      default:
        final v = x * s.width / imageSize.width;
        return lens == CameraLensDirection.back ? v : s.width - v;
    }
  }

  double _y(double y, Size s) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        return y * s.height / (Platform.isIOS ? imageSize.height : imageSize.width);
      default:
        return y * s.height / imageSize.height;
    }
  }

  static const _bones = [
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow],
    [PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow],
    [PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee],
    [PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
    [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee],
    [PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = warn ? const Color(0xFFFF6B5E) : Colors.greenAccent;
    for (final b in _bones) {
      final a = pose.landmarks[b[0]], c = pose.landmarks[b[1]];
      if (a == null || c == null || a.likelihood < .4 || c.likelihood < .4) {
        continue;
      }
      canvas.drawLine(Offset(_x(a.x, size), _y(a.y, size)),
          Offset(_x(c.x, size), _y(c.y, size)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant SkeletonPainter old) => true;
}
