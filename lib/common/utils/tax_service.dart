import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class TaxService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<void> saveProfileAndGenerateEvents({
    required String businessType,
    required String vatType,
    required bool hasEmployees,
    required bool hasVehicle,
    required bool hasProperty,
    required bool hasLicense,
  }) async {
    final userId = _supabase.auth.currentUser!.id;

    // [수정됨] 1. 프로필 저장 (이제 상세 설정도 같이 저장함!)
    await _supabase.from('tax_profiles').upsert({
      'user_id': userId,
      'business_type': businessType,
      'vat_type': vatType,
      'has_employees': hasEmployees,
      'has_vehicle': hasVehicle,   // 추가됨
      'has_property': hasProperty, // 추가됨
      'has_license': hasLicense,   // 추가됨
      //'updated_at': DateTime.now().toIso8601String(),
    });

    // 2. 기존 일정 삭제
    await _supabase.from('tax_events').delete().eq('user_id', userId);

    // 3. 새 일정 생성 로직 (3년치)
    List<Map<String, dynamic>> newEvents = [];
    int currentYear = DateTime.now().year;

    for (int i = 0; i < 3; i++) {
      int year = currentYear + i;

      // (A) 부가세
      if (vatType == 'general') {
        newEvents.add(_createEvent(userId, '1기 부가세 확정신고', 'vat', '$year-07-25'));
        newEvents.add(_createEvent(userId, '2기 부가세 확정신고', 'vat', '${year + 1}-01-25'));
      } else if (vatType == 'simplified') {
        newEvents.add(_createEvent(userId, '부가세 확정신고 (간이)', 'vat', '${year + 1}-01-25'));
      }

      // (B) 소득세
      if (businessType == 'individual') {
        newEvents.add(_createEvent(userId, '종합소득세 신고', 'income', '$year-05-31'));
      } else {
        newEvents.add(_createEvent(userId, '법인세 신고', 'income', '$year-03-31'));
        newEvents.add(_createEvent(userId, '법인세 중간예납', 'income', '$year-08-31'));
      }

      // (C) 지방세
      if (hasLicense) newEvents.add(_createEvent(userId, '등록면허세(면허분) 납부', 'local', '$year-01-31'));
      if (hasVehicle) {
        newEvents.add(_createEvent(userId, '1기 자동차세 납부', 'car', '$year-06-30'));
        newEvents.add(_createEvent(userId, '2기 자동차세 납부', 'car', '$year-12-31'));
      }
      if (hasProperty) {
        newEvents.add(_createEvent(userId, '주민세(사업소분) 신고납부', 'local', '$year-08-31'));
        newEvents.add(_createEvent(userId, '재산세(건물분) 납부', 'property', '$year-07-31'));
        newEvents.add(_createEvent(userId, '재산세(토지분) 납부', 'property', '$year-09-30'));
      }

      // (D) 직원 관련
      if (hasEmployees) {
        for (int month = 1; month <= 12; month++) {
          DateTime nextMonth10 = DateTime(year, month + 1, 10);
          String dueDateStr = DateFormat('yyyy-MM-dd').format(nextMonth10);
          newEvents.add(_createEvent(userId, '$month월분 원천세 납부', 'wht', dueDateStr));
          newEvents.add(_createEvent(userId, '$month월분 4대보험 납부', 'insure', dueDateStr));
        }
      }
    }

    // 4. DB 일괄 저장
    if (newEvents.isNotEmpty) {
      await _supabase.from('tax_events').insert(newEvents);
    }
  }

  // [NEW] 저장된 설정 불러오기 함수 (페이지 열릴 때 쓸 것임)
  Future<Map<String, dynamic>?> loadProfile() async {
    try {
      final userId = _supabase.auth.currentUser!.id;
      final data = await _supabase.from('tax_profiles').select().eq('user_id', userId).maybeSingle();
      return data;
    } catch (e) {
      return null;
    }
  }

  Map<String, dynamic> _createEvent(String uid, String title, String type, String date) {
    return {
      'user_id': uid, 'title': title, 'type': type, 'due_date': date, 'amount': 0, 'is_paid': false,
    };
  }
}