import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'pages/home_page.dart';
import 'pages/take_picture_page.dart';
import 'pages/print_page.dart';
import 'widgets/tap_guard.dart';
import 'widgets/booth_scaffold.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Handle Flutter engine errors gracefully
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('Flutter Error: ${details.exception}');
    debugPrint('Stack trace: ${details.stack}');
  };

  // Platform error handling removed for compatibility

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      // Instant page switches — a kiosk feels more responsive without the
      // default push animation, and it avoids taps landing mid-transition.
      defaultTransition: Transition.noTransition,
      transitionDuration: Duration.zero,
      // Persistent opaque backdrop beneath the whole navigator. Without it the
      // instant route swap leaves a one-frame gap where the transparent page
      // Scaffolds commit transparent pixels and Ubuntu Frame's own background
      // flashes through. Painting the brand gradient here every frame keeps a
      // route change seamless — the same gradient is always on screen.
      builder: (context, child) => DecoratedBox(
        decoration: const BoxDecoration(gradient: kBoothGradient),
        child: child ?? const SizedBox.shrink(),
      ),
      getPages: [
        GetPage(
          name: '/',
          page: () => const TapGuard(child: HomePage()),
        ),
        GetPage(
          name: '/take-picture-page',
          page: () => const TapGuard(child: TakePicturePage()),
        ),
        GetPage(
          name: '/print-page',
          page: () => const TapGuard(child: PrintPage()),
        )
      ],
      title: 'Ubu4Cut',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
        fontFamily: 'Ubuntu',
        fontFamilyFallback: const ['NotoSansKR'],
        // Touch-kiosk sizing: large, finger-friendly buttons everywhere so taps
        // don't miss. Individual buttons may still override via their own style.
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(220, 72),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
            textStyle: const TextStyle(
                fontFamily: 'Ubuntu',
                fontSize: 22,
                fontWeight: FontWeight.bold),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(200, 64),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            textStyle: const TextStyle(
                fontFamily: 'Ubuntu',
                fontSize: 20,
                fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}
