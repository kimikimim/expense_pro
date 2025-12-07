import 'package:intl/intl.dart';
import '../../data/models/transaction_model.dart';
import 'package:uuid/uuid.dart';

class TextParser {
  static TransactionModel? parse(String text) {
    try {
      // [안전장치 1] 텍스트가 너무 길면(200자 이상) 결제 문자가 아님 -> 무시
      if (text.length > 200) return null;

      // [안전장치 2] 코드 문법({, }, ;)이 포함되어 있으면 -> 무시
      if (text.contains('{') || text.contains('}') || text.contains(';')) return null;

      // 1. 금액 추출
      final amountRegex = RegExp(r'([\d,]+)(원| 원)?');
      final allMatches = amountRegex.allMatches(text);
      
      int? amount;
      for (final match in allMatches) {
        String potentialAmount = match.group(1)!.replaceAll(',', '');
        // 숫자가 너무 작거나(100원 미만), 너무 크면(10억 이상) 무시
        if (potentialAmount.length > 2 && int.tryParse(potentialAmount) != null) {
          int val = int.parse(potentialAmount);
          if (val > 100 && val < 1000000000) {
            amount = val;
            break; 
          }
        }
      }

      if (amount == null) return null;

      // 2. 날짜 추출
      final dateRegex = RegExp(r'(\d{1,2})[/.](\d{1,2})');
      final dateMatch = dateRegex.firstMatch(text);
      
      DateTime date = DateTime.now();
      if (dateMatch != null) {
        final month = int.parse(dateMatch.group(1)!);
        final day = int.parse(dateMatch.group(2)!);
        date = DateTime(DateTime.now().year, month, day);
      }

      // 3. 상호명 추출
      String storeName = text;
      storeName = storeName.replaceAll(RegExp(r'[\d,]+(원)?'), '') // 금액 삭제
                           .replaceAll(dateRegex, '') // 날짜 삭제
                           .replaceAll(RegExp(r'\[.*?\]'), '') // [Web발신] 삭제
                           .replaceAll('Web발신', '')
                           .replaceAll('승인', '')
                           .replaceAll('사용', '')
                           .replaceAll('일시불', '')
                           .trim();
      
      storeName = storeName.replaceAll('\n', ' ').trim(); // 줄바꿈 제거

      // [안전장치 3] 상호명이 여전히 너무 길면(20자 이상) 잘라버림
      if (storeName.length > 20) {
        storeName = storeName.substring(0, 20); 
      }
      
      if (storeName.length < 2) storeName = "사용처 미상";

      // 4. 모델 생성 (필수 파라미터 3가지 추가)
      return TransactionModel(
        id: const Uuid().v4(),
        userId: 'temp_user',
        date: date,
        amount: amount,
        storeName: storeName.trim(),
        category: '미분류',
        method: '카드(파싱)',
        receiptUrl: null,
        
        // ▼▼▼ [수정된 부분] 필수 파라미터 추가 ▼▼▼
        transactionType: 'expense', // SMS 결제 문자는 지출로 간주
        accountId: 'ParsedSMS',      // 임시 계좌 ID
        isPaid: true,               // 결제 완료로 간주
      );
    } catch (e) {
      // (로깅 필요 시 여기에 추가)
      return null;
    }
  }
}