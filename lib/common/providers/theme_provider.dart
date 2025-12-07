import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 1. 상태를 관리하는 클래스 (Notifier)
class ThemeNotifier extends StateNotifier<ThemeMode> {
  // 초기값은 Light로 시작 (깜빡임 방지)
  ThemeNotifier() : super(ThemeMode.light) {
    _loadTheme();
  }

  // 저장된 테마 불러오기
  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool('isDark');

    // 값이 없거나(null) false면 라이트 모드, true면 다크 모드
    if (isDark == true) {
      state = ThemeMode.dark;
    } else {
      state = ThemeMode.light;
    }
  }

  // 테마 변경 및 저장
  Future<void> toggleTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDark', isDark); // 저장
    state = isDark ? ThemeMode.dark : ThemeMode.light; // 상태 업데이트
  }
}

// 2. 전역 변수로 Provider 정의 (★ 이 부분이 없어서 에러가 났던 겁니다)
final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  return ThemeNotifier();
});