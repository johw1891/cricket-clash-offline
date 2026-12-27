import 'package:material_ui/material_ui.dart';

import 'data/repositories/career_repository.dart';
import 'data/services/ad_service.dart';
import 'data/services/local_storage_service.dart';
import 'ui/core/app_theme.dart';
import 'ui/features/home/views/home_screen.dart';
import 'ui/features/splash/views/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = LocalStorageService();
  final careerRepository = CareerRepository(storage: storage)..load();
  final adService = AdService()..initialize();
  runApp(
    CricketClashApp(
      careerRepository: careerRepository,
      adService: adService,
    ),
  );
}

class CricketClashApp extends StatelessWidget {
  const CricketClashApp({
    super.key,
    required this.careerRepository,
    this.adService,
    this.skipSplash = false,
  });

  final CareerRepository careerRepository;
  final AdService? adService;
  final bool skipSplash;

  @override
  Widget build(BuildContext context) {
    final ads = adService ?? AdService(enabled: false);
    return MaterialApp(
      title: 'Cricket Clash Offline',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      home: skipSplash
          ? HomeScreen(
              careerRepository: careerRepository,
              adService: ads,
            )
          : SplashScreen(
              careerRepository: careerRepository,
              adService: ads,
            ),
    );
  }
}
