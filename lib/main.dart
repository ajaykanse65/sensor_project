import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:proximity_sensor/proximity_sensor.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  runApp(const SensorDemoApp());
}

class SensorDemoApp extends StatelessWidget {
  const SensorDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sensor Demo',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2F6BFF),
        useMaterial3: true,
      ),
      home: const SensorHomePage(),
    );
  }
}

class SensorHomePage extends StatefulWidget {
  const SensorHomePage({super.key});

  @override
  State<SensorHomePage> createState() => _SensorHomePageState();
}

class _SensorHomePageState extends State<SensorHomePage> {
  // Accelerometer
  StreamSubscription? _accSub;
  double accX = 0, accY = 0, accZ = 0;
  bool accPassed = false;

  // Gyroscope
  StreamSubscription? _gyroSub;
  double gyroX = 0, gyroY = 0, gyroZ = 0;
  bool gyroPassed = false;

  // Proximity
  StreamSubscription? _proxSub;
  bool isNear = false;
  bool proxToggledOnce = false;

  // Magnetometer
  StreamSubscription? _magSub;
  double magX = 0, magY = 0, magZ = 0;
  double headingDeg = 0; // computed heading (0-360)
  bool magChanged = false;

  // simple smoothing
  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void initState() {
    super.initState();

    // Accelerometer
    _accSub = accelerometerEvents.listen((e) {
      setState(() {
        accX = _lerp(accX, e.x, 0.35);
        accY = _lerp(accY, e.y, 0.35);
        accZ = _lerp(accZ, e.z, 0.35);
        final magnitude = sqrt(accX * accX + accY * accY + accZ * accZ);
        // pass if user shakes/tilts a bit beyond ~2g (tweak if needed)
        if (!accPassed && magnitude > 18.0) accPassed = true;
      });
    });

    // Gyroscope
    if (Platform.isAndroid || Platform.isIOS) {
      _gyroSub = gyroscopeEvents.listen((e) {
        setState(() {
          gyroX = e.x;
          gyroY = e.y;
          gyroZ = e.z;
          if (!gyroPassed && (gyroX.abs() > 1 || gyroY.abs() > 1 || gyroZ.abs() > 1)) {
            gyroPassed = true;
          }
        });
      });
    } else {
      setState(() {
        gyroX = gyroY = gyroZ = 0.0;
        gyroPassed = false;
      });
    }

    // Proximity
    _proxSub = ProximitySensor.events.listen((value) {
      setState(() {
        final newIsNear = value > 0;
        if (newIsNear != isNear) {
          proxToggledOnce = true; // saw a change Near<->Far at least once
        }
        isNear = newIsNear;
      });
    });

    // Magnetometer
    if (Platform.isAndroid || Platform.isIOS) {
      _magSub = magnetometerEvents.listen((e) {
        setState(() {
          magX = e.x;
          magY = e.y;
          magZ = e.z;

          final radians = atan2(magY, magX);
          var deg = radians * 180 / pi;
          if (deg < 0) deg += 360;
          headingDeg = deg;

          if (!magChanged && (headingDeg > 20 && headingDeg < 340)) {
            magChanged = true;
          }
        });
      });
    } else {
      setState(() {
        magX = magY = magZ = 0.0;
        headingDeg = 0;
        magChanged = false;
      });
    }
  }

  @override
  void dispose() {
    _accSub?.cancel();
    _gyroSub?.cancel();
    _proxSub?.cancel();
    _magSub?.cancel();
    super.dispose();
  }

  void _resetAll() {
    setState(() {
      accPassed = false;
      gyroPassed = false;
      proxToggledOnce = false;
      magChanged = false;
    });
  }

  Widget _sensorCard({
    required String title,
    required List<Widget> rows,
    required bool passed,
    String? tip,
    VoidCallback? onRunHint,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: passed ? Colors.green.withOpacity(.12) : Colors.orange.withOpacity(.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(children: [
                  Icon(passed ? Icons.check_circle : Icons.pending,
                      size: 18, color: passed ? Colors.green : Colors.orange),
                  const SizedBox(width: 6),
                  Text(passed ? 'Pass' : 'Awaiting', style: TextStyle(
                    color: passed ? Colors.green : Colors.orange,
                    fontWeight: FontWeight.w600,
                  )),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            ...rows,
            if (tip != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(tip, style: const TextStyle(fontSize: 12))),
                ],
              ),
            ],
            if (onRunHint != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onRunHint,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('How to test'),
                ),
              )
            ]
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = const TextStyle(fontFamily: 'monospace', fontSize: 14);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mobile Health Checkup • Sensors'),
        centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _resetAll),
        ],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Move, rotate, cover the top sensor, or turn in place to exercise each sensor. '
                  'Each card turns to “Pass” once activity is detected.',
              style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color),
            ),
          ),
          const SizedBox(height: 8),

          // Accelerometer
          _sensorCard(
            title: 'Accelerometer',
            passed: accPassed,
            tip: 'Shake or tilt the phone briskly.',
            rows: [
              Text('x: ${accX.toStringAsFixed(2)}   y: ${accY.toStringAsFixed(2)}   z: ${accZ.toStringAsFixed(2)}', style: textStyle),
            ],
          ),

          // Gyroscope
          _sensorCard(
            title: 'Gyroscope',
            passed: gyroPassed,
            tip: 'Rotate the phone quickly along any axis.',
            rows: [
              Text('x: ${gyroX.toStringAsFixed(2)}   y: ${gyroY.toStringAsFixed(2)}   z: ${gyroZ.toStringAsFixed(2)}', style: textStyle),
            ],
          ),

          // Proximity
          _sensorCard(
            title: 'Proximity',
            passed: proxToggledOnce,
            tip: 'Cover/uncover the top bezel area (near the earpiece).',
            rows: [
              Row(
                children: [
                  const Text('state: ', style: TextStyle(fontWeight: FontWeight.w600)),
                  Text(isNear ? 'NEAR' : 'FAR',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isNear ? Colors.red : Colors.green,
                      )),
                ],
              ),
            ],
          ),

          // Magnetometer (Compass-ish)
          _sensorCard(
            title: 'Magnetometer',
            passed: magChanged,
            tip: 'Slowly turn in place or rotate the phone on a flat surface.',
            rows: [
              Text('x: ${magX.toStringAsFixed(2)}   y: ${magY.toStringAsFixed(2)}   z: ${magZ.toStringAsFixed(2)}', style: textStyle),
              const SizedBox(height: 6),
              Text('heading: ${headingDeg.toStringAsFixed(0)}°', style: textStyle),
            ],
          ),

          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.icon(
              onPressed: _resetAll,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset All Tests'),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
