import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/presentation/settings_screen.dart';
import '../domain/qibla_math.dart';
import '../../../core/i18n/tr.dart';

/// تحديد القبلة: بالكاميرا (توجّه الموبايل قدامك) أو بالبوصلة (الموبايل نايم).
/// الصورة ما بتتحفظش وما بتطلعش من الموبايل؛ الكاميرا للعرض بس.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

enum _Mode { camera, compass }

class _QiblaScreenState extends State<QiblaScreen> with WidgetsBindingObserver {
  SettingsService get _s => SettingsService.instance;

  _Mode _mode = _Mode.camera;
  StreamSubscription<CompassEvent>? _sub;
  bool _noSensor = false;
  double? _heading; // من الشمال الجغرافي، بعد التنعيم.

  // أجهزة كتير (خصوصًا التابلت) مفيهاش حساس مغناطيسي، والمكتبة ساعتها
  // بتبعت نفس القراية كل مرة، فالسهم بيقف في اتجاه غلط. لو القراية ما
  // اتغيرتش خالص لمدة كام ثانية، أو مفيش قرايات أصلًا، بنعتبر إن مفيش بوصلة.
  Timer? _sensorCheck;
  double? _firstRaw;
  bool _rawVaried = false;
  bool _wasFacing = false;

  CameraController? _camera;
  String? _cameraError;
  bool _cameraStarting = false;

  late final double _qibla = qiblaBearing(_s.latitude!, _s.longitude!);
  late final double _declination =
      magneticDeclination(_s.latitude!, _s.longitude!);

  bool get _hasLocation => _s.hasLocation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_hasLocation) {
      _listenCompass();
      _startCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _sensorCheck?.cancel();
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_hasLocation) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final c = _camera;
      _camera = null;
      c?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _mode == _Mode.camera) {
      _startCamera();
    }
  }

  void _listenCompass() {
    final events = FlutterCompass.events;
    if (events == null) {
      setState(() => _noSensor = true);
      return;
    }
    _sensorCheck = Timer(kCompassCheckDuration, () {
      if (!_rawVaried && mounted) {
        _sub?.cancel();
        setState(() {
          _noSensor = true;
          _heading = null;
        });
      }
    });
    _sub = events.listen((e) {
      final raw = _trueHeading(e);
      if (raw == null) return;
      if (_firstRaw == null) {
        _firstRaw = raw;
      } else if (!_rawVaried && turnAngle(raw, _firstRaw!).abs() > 0.01) {
        _rawVaried = true;
      }
      // لحد ما نتأكد إن الحساس بيتحرك، مانعرضش اتجاه ممكن يكون غلط.
      if (!_rawVaried) return;
      final h = smoothHeading(_heading, raw);
      final facing = isFacingQibla(turnAngle(_qibla, h));
      if (facing && !_wasFacing) HapticFeedback.mediumImpact();
      _wasFacing = facing;
      if (mounted) setState(() => _heading = h);
    }, onError: (_) {
      if (mounted) {
        setState(() {
          _noSensor = true;
          _heading = null;
        });
      }
    });
  }

  /// قراية البوصلة من الشمال الجغرافي.
  /// أندرويد بيدي الشمال المغناطيسي (وبيظبط نفسه لو الموبايل واقف)، فبنزود
  /// الانحراف المغناطيسي. آيفون بيدي الجغرافي وهو نايم، والمغناطيسي في وضع
  /// الكاميرا.
  double? _trueHeading(CompassEvent e) {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    if (ios && _mode == _Mode.camera) {
      final h = e.headingForCameraMode;
      return h == null ? null : normalize360(h + _declination);
    }
    final h = e.heading;
    if (h == null) return null;
    return ios ? normalize360(h) : normalize360(h + _declination);
  }

  Future<void> _startCamera() async {
    if (_camera != null || _cameraStarting) return;
    _cameraStarting = true;
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        _cameraError = tr('مفيش كاميرا في الموبايل ده. استخدم البوصلة.');
        return;
      }
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final c = CameraController(
        back,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await c.initialize();
      if (!mounted || _mode != _Mode.camera) {
        await c.dispose();
        return;
      }
      _camera = c;
      _cameraError = null;
    } on CameraException catch (e) {
      _cameraError = e.code.contains('Denied') || e.code.contains('denied')
          ? tr('محتاجين إذن الكاميرا عشان نعرض القبلة عليها. تقدر تسمح بيه من إعدادات الموبايل، أو تستخدم البوصلة.')
          : tr('الكاميرا مش شغالة دلوقتي. استخدم البوصلة.');
    } catch (_) {
      _cameraError = tr('الكاميرا مش شغالة دلوقتي. استخدم البوصلة.');
    } finally {
      _cameraStarting = false;
      if (mounted) setState(() {});
    }
  }

  void _setMode(_Mode m) {
    if (m == _mode) return;
    setState(() {
      _mode = m;
      _heading = null;
    });
    if (m == _Mode.camera) {
      _startCamera();
    } else {
      final c = _camera;
      _camera = null;
      c?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasLocation) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('القبلة'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('محتاجين موقعك عشان نحسب اتجاه القبلة'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                  child: Text(tr('حدد موقعك')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final heading = _heading;
    final turn = heading == null ? null : turnAngle(_qibla, heading);
    final facing = turn != null && isFacingQibla(turn);
    final camera = _mode == _Mode.camera;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('القبلة')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<_Mode>(
              segments: [
                ButtonSegment(
                  value: _Mode.camera,
                  icon: Icon(Icons.photo_camera_outlined),
                  label: Text(tr('الكاميرا')),
                ),
                ButtonSegment(
                  value: _Mode.compass,
                  icon: Icon(Icons.explore_outlined),
                  label: Text(tr('البوصلة')),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => _setMode(s.first),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: camera
                ? _CameraView(
                    controller: _camera,
                    error: _cameraError,
                    turn: turn,
                    facing: facing,
                    onUseCompass: () => _setMode(_Mode.compass),
                  )
                : heading == null
                    ? _NoHeading(noSensor: _noSensor)
                    : _CompassView(
                        heading: heading,
                        qibla: _qibla,
                        facing: facing,
                      ),
          ),
          _InfoPanel(
            qibla: _qibla,
            turn: turn,
            noSensor: _noSensor,
            hint: camera
                ? tr('امسك الموبايل واقف قدامك ولف بنفسك لحد ما السهم يبقى لفوق.')
                : tr('حط الموبايل نايم على سطح مستوي وبعيد عن الحديد والمغناطيس.'),
          ),
        ],
      ),
    );
  }
}

class _CameraView extends StatelessWidget {
  const _CameraView({
    required this.controller,
    required this.error,
    required this.turn,
    required this.facing,
    required this.onUseCompass,
  });

  final CameraController? controller;
  final String? error;
  final double? turn;
  final bool facing;
  final VoidCallback onUseCompass;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, size: 48),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: onUseCompass,
                child: Text(tr('استخدم البوصلة')),
              ),
            ],
          ),
        ),
      );
    }
    final size = c?.value.previewSize;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (c != null && c.value.isInitialized)
          ClipRect(
            child: size == null
                ? CameraPreview(c)
                : FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      // الكاميرا بتدي المقاس بالعرض، والموبايل واقف.
                      width: size.height,
                      height: size.width,
                      child: CameraPreview(c),
                    ),
                  ),
          )
        else
          const ColoredBox(
            color: Colors.black,
            child: Center(child: CircularProgressIndicator()),
          ),
        Center(child: _Arrow(turn: turn, facing: facing, size: 160)),
      ],
    );
  }
}

/// السهم: لفوق = قدامك. بيلف ناحية القبلة، وبيبقى دهبي لما تكون متجه ليها.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.turn, required this.facing, required this.size});

  final double? turn;
  final bool facing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = turn;
    if (t == null) {
      return const SizedBox.shrink();
    }
    return Semantics(
      label: turnHint(t),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: (facing ? AppColors.gold : AppColors.green)
              .withValues(alpha: 0.55),
          border: Border.all(color: Colors.white, width: 3),
        ),
        child: Transform.rotate(
          angle: t * math.pi / 180,
          child: Icon(
            facing ? Icons.check_circle_outline : Icons.navigation,
            size: size * 0.6,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// مكان البوصلة لما مفيش قراية: يا إما لسه بنقرا، يا إما مفيش حساس.
class _NoHeading extends StatelessWidget {
  const _NoHeading({required this.noSensor});

  final bool noSensor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: noSensor
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.explore_off_outlined, size: 64),
                  const SizedBox(height: 12),
                  Text(
                    tr('الجهاز ده مفيهوش حساس بوصلة شغال، فالتطبيق مايقدرش يعرف إنت متجه فين.'),
                    textAlign: TextAlign.center,
                  ),
                ],
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}

class _CompassView extends StatelessWidget {
  const _CompassView({
    required this.heading,
    required this.qibla,
    required this.facing,
  });

  final double? heading;
  final double qibla;
  final bool facing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = heading;
    return LayoutBuilder(builder: (context, box) {
      final d = math.min(box.maxWidth, box.maxHeight) * 0.85;
      return Center(
        child: SizedBox(
          width: d,
          height: d,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // القرص بيلف عكس الموبايل، فالشمال والكعبة يفضلوا في مكانهم.
              Transform.rotate(
                angle: -(h ?? 0) * math.pi / 180,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: facing ? AppColors.gold : theme.colorScheme.outline,
                      width: facing ? 4 : 2,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            tr('ش'),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: theme.colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Transform.rotate(
                        angle: qibla * math.pi / 180,
                        child: const Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Icon(Icons.mosque,
                                color: AppColors.gold, size: 36),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Icon(
                Icons.navigation,
                size: d * 0.3,
                color: facing ? AppColors.gold : theme.colorScheme.primary,
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.qibla,
    required this.turn,
    required this.noSensor,
    required this.hint,
  });

  final double qibla;
  final double? turn;
  final bool noSensor;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = turn;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              noSensor
                  ? tr('الموبايل ده مفيهوش حساس بوصلة')
                  : t == null
                      ? tr('بنقرا البوصلة...')
                      : turnHint(t),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: t != null && isFacingQibla(t) ? AppColors.gold : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              trf('القبلة {0}° من الشمال', [qibla.toStringAsFixed(0)]),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              noSensor
                  ? tr('القبلة من الشمال بالدرجة دي، فاستخدمها مع بوصلة موبايل تاني أو بوصلة عادية.')
                  : trf('{0} لو الاتجاه مش ثابت، حرّك الموبايل في الهوا على شكل رقم 8.', [hint]),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
