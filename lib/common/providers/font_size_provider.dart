import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 1~5단계 상태 관리
class FontSizeNotifier extends StateNotifier<int> {
  // 기본값은 3 (보통)
  FontSizeNotifier() : super(3) {
    _loadFontSize();
  }

  // 저장된 크기 불러오기
  Future<void> _loadFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    // 저장된 값이 없으면 3(보통)으로 설정
    state = prefs.getInt('fontSizeLevel') ?? 3;
  }

  // 크기 변경 및 저장
  Future<void> setFontSize(int level) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('fontSizeLevel', level);
    state = level;
  }
}

final fontSizeProvider = StateNotifierProvider<FontSizeNotifier, int>((ref) {
  return FontSizeNotifier();
});

// 단계별 실제 배율 (Scale Factor) 계산 로직
// 1단계(0.85배) ~ 5단계(1.15배)
double getFontScale(int level) {
  switch (level) {
    case 1: return 0.85; // 작게
    case 2: return 0.92;
    case 3: return 1.0;  // 보통 (기본)
    case 4: return 1.08;
    case 5: return 1.15; // 크게
    default: return 1.0;
  }
}