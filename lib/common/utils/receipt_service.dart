import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:image_picker/image_picker.dart'; // [중요] XFile 사용을 위해 추가
import '../../data/models/transaction_model.dart';

class ReceiptService {
  // ⚠️ [중요] 여기에 OpenAI API Key를 꼭 넣어주세요! (sk-...)
  static const String _apiKey = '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'; 

  // 입력 타입을 File -> XFile로 변경 (웹 호환성 해결)
  static Future<TransactionModel?> analyzeReceipt(XFile imageFile) async {
    try {
      // 1. 이미지를 Base64 텍스트로 변환
      // XFile의 readAsBytes는 웹/앱 모두에서 작동합니다.
      final imageBytes = await imageFile.readAsBytes();
      String base64Image = base64Encode(imageBytes);

      // 2. GPT-4o-mini에게 요청 보내기
      final url = Uri.parse('https://api.openai.com/v1/chat/completions');
      
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          "model": "gpt-4o-mini",
          "messages": [
            {
              "role": "system",
              "content": "You are a helpful receipt analyzer. Return ONLY a JSON object."
            },
            {
              "role": "user",
              "content": [
                {
                  "type": "text",
                  "text": "이 영수증 사진을 분석해서 다음 JSON 형식으로 알려줘. 한국어로 대답해. \n"
                          "Format: {\"storeName\": \"상호명\", \"date\": \"YYYY-MM-DD\", \"amount\": 숫자(원단위), \"category\": \"식비/교통/쇼핑/비즈니스/기타 중 택1\", \"memo\": \"간단한품목요약\"}\n"
                          "날짜나 금액이 안 보이면 현재 날짜와 0으로 채워."
                },
                {
                  "type": "image_url",
                  "image_url": {
                    "url": "data:image/jpeg;base64,$base64Image"
                  }
                }
              ]
            }
          ],
          "max_tokens": 500,
          "response_format": { "type": "json_object" }
        }),
      );

      // 3. 응답 처리
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        final content = responseData['choices'][0]['message']['content'];
        final jsonResult = jsonDecode(content);

        print("🤖 AI 분석 결과: $jsonResult");

        return TransactionModel(
          id: const Uuid().v4(),
          userId: 'temp_user',
          date: DateTime.tryParse(jsonResult['date']) ?? DateTime.now(),
          amount: jsonResult['amount'] is int ? jsonResult['amount'] : int.parse(jsonResult['amount'].toString()),
          storeName: jsonResult['storeName'] ?? '상호명 미상',
          category: jsonResult['category'],
          memo: jsonResult['memo'],
          method: '카드',
          receiptUrl: null,

          // ▼▼▼ [오류 수정 및 필수 필드 추가] ▼▼▼
          cashReceiptType: jsonResult['cashReceiptType'], // JSON에서 직접 가져오도록 수정
          accountId: 'Receipt_Service',
          transactionType: jsonResult['type'] ?? 'expense', // JSON에서 가져오거나 기본값 사용
          isPaid: jsonResult['isPaid'] ?? true,               // JSON에서 가져오거나 기본값 사용
        );
      } else {
        print("API 오류: ${response.statusCode} - ${response.body}");
        return null;
      }
    } catch (e) {
      print("분석 실패: $e");
      return null;
    }
  }
}