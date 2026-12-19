import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'firebase_options_dev.dart';
import 'auth/login_page_dev.dart';
import 'pages/dashboard_page.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DevFirebaseOptions.currentPlatform);

  await initializeDateFormatting('id_ID', null);
  await AuthService.restoreSession();
  runApp(const MyAppDev());
}

class MyAppDev extends StatelessWidget {
  const MyAppDev({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1D4ED8)),
        tabBarTheme: const TabBarThemeData(
          labelColor: Colors.white,
          unselectedLabelColor: Color(0xCCFFFFFF),
          indicatorColor: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1D4ED8),
          foregroundColor: Colors.white,
          elevation: 2,
          iconTheme: IconThemeData(color: Colors.white),
          actionsIconTheme: IconThemeData(color: Colors.white),
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // 🔥 PENANDA JELAS INI DEV
      title: 'Gudang App (DEV)',

      home: Stack(
        children: [
          AuthService.currentUser == null ? DevLoginPage() : DashboardPage(),

          // 🔴 Banner DEV
          Positioned(
            top: 0,
            right: 0,
            child: Banner(
              message: 'DEV',
              location: BannerLocation.topEnd,
              color: Colors.red,
            ),
          ),
        ],
      ),
    );
  }
}
