import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'presentation/pages/home_page.dart';
import 'presentation/pages/user_type_page.dart';
import 'presentation/pages/login_page.dart';
import 'common/providers/theme_provider.dart';
import 'common/providers/font_size_provider.dart'; // [필수]

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();

  await Supabase.initialize(
    url: 'https://sdexjsxaptfxfkqhswjq.supabase.co', 
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNkZXhqc3hhcHRmeGZrcWhzd2pxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjQ2MDkyNzAsImV4cCI6MjA4MDE4NTI3MH0.RFfPw54DKHvPvslTUd9xSXwZLeWr0RKVFAqqj8cpn1w',
  );

  final prefs = await SharedPreferences.getInstance();

  // 테마 초기 설정 (없으면 라이트모드 강제)
  if (prefs.getBool('isDark') == null) {
    await prefs.setBool('isDark', false); 
  }
  
  final userType = prefs.getString('user_type');
  final session = Supabase.instance.client.auth.currentSession;

  Widget startPage;
  if (session == null) {
    startPage = const LoginPage();
  } else {
    if (userType == null) {
      startPage = const UserTypePage();
    } else {
      startPage = const HomePage();
    }
  }

  runApp(
    ProviderScope(
      child: MyApp(startPage: startPage),
    ),
  );
}

class MyApp extends ConsumerWidget {
  final Widget startPage;

  const MyApp({super.key, required this.startPage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);

    // 1. 현재 글자 크기 레벨을 가져와서 배율 계산
    final fontSizeLevel = ref.watch(fontSizeProvider);
    final double textScale = getFontScale(fontSizeLevel);

    return MaterialApp(
      title: 'BizExpense',
      debugShowCheckedModeBanner: false,
      
      themeMode: themeMode, 
      
      // 라이트 모드
      theme: ThemeData(
        primarySwatch: Colors.blueGrey,
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.grey[100],
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
      ),
      
      // 다크 모드
      darkTheme: ThemeData(
        primarySwatch: Colors.blueGrey,
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        cardColor: const Color(0xFF1E1E1E),
        dialogBackgroundColor: const Color(0xFF1E1E1E),
      ),

      // ★ [핵심] 여기가 빠져있었습니다! 이 부분이 있어야 글자 크기가 변합니다.
      builder: (context, child) {
        return MediaQuery(
          // 앱 전체에 계산된 textScale을 강제로 적용
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },

      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ko', 'KR'),
        Locale('en', 'US'),
      ],
      home: startPage,
    );
  }
}