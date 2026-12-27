import 'package:material_ui/material_ui.dart';

import 'data/repositories/career_repository.dart';
import 'data/services/local_storage_service.dart';
import 'ui/core/app_theme.dart';
import 'ui/features/home/views/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = LocalStorageService();
  final careerRepository = CareerRepository(storage: storage)..load();
  runApp(CricketClashApp(careerRepository: careerRepository));
}

class CricketClashApp extends StatelessWidget {
  const CricketClashApp({super.key, required this.careerRepository});

  final CareerRepository careerRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cricket Clash Offline',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      home: HomeScreen(careerRepository: careerRepository),
    );
  }
}
