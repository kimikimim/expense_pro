import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import '../models/transaction_model.dart';

class TransactionRepository {
  final SupabaseClient _supabase = Supabase.instance.client;

  // 1. 가져오기
  Future<List<TransactionModel>> getTransactions() async {
    try {
      final data = await _supabase
          .from('transactions')
          .select()
          .order('transaction_date', ascending: false);
      return (data as List).map((json) => TransactionModel.fromJson(json)).toList();
    } catch (e) {
      print("데이터 에러: $e");
      return [];
    }
  }

  // 2. 새로 저장하기 (Insert)
    Future<bool> addTransaction(TransactionModel transaction) async {
    try {
      // [핵심] 로그인한 사용자의 ID 가져오기
      final userId = _supabase.auth.currentUser?.id;
      
      if (userId == null) return false; // 로그인 안 됐으면 저장 불가

      // 모델 데이터를 JSON으로 바꾸되, user_id는 진짜 ID로 덮어씌움
      final data = transaction.toJson();
      data['user_id'] = userId; 

      await _supabase.from('transactions').insert(data);
      return true;
    } catch (e) {
      print("저장 에러: $e");
      return false;
    }
  }

  // [NEW] 3. 수정하기 (Update)
  Future<bool> updateTransaction(TransactionModel transaction) async {
    try {
      await _supabase
          .from('transactions')
          .update(transaction.toJson()) // 내용 갈아끼우기
          .eq('id', transaction.id);    // id가 같은 녀석만
      return true;
    } catch (e) {
      print("수정 에러: $e");
      return false;
    }
  }

  // 4. 이미지 업로드 (기존 유지)
  Future<String?> uploadReceiptImage(XFile imageFile) async {
    try {
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_receipt.jpg';
      final bytes = await imageFile.readAsBytes();
      await _supabase.storage.from('receipts').uploadBinary(
        fileName,
        bytes,
        fileOptions: const FileOptions(contentType: 'image/jpeg'),
      );
      return _supabase.storage.from('receipts').getPublicUrl(fileName);
    } catch (e) {
      return null;
    }
  }
    // [NEW] 4. 삭제하기 (Delete)
  Future<bool> deleteTransaction(String id) async {
    try {
      await _supabase
          .from('transactions')
          .delete()
          .eq('id', id); // id가 같은 녀석을 찾아서 삭제
      return true;
    } catch (e) {
      print("삭제 에러: $e");
      return false;
    }
  }
  // ... (기존 코드) ...

  // [NEW] 중복 없이 모든 상호명 가져오기 (자동완성용)
  Future<List<String>> getAllStoreNames() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return [];

      // store_name만 싹 가져옴
      final data = await _supabase
          .from('transactions')
          .select('store_name')
          .eq('user_id', userId);

      // 중복 제거 (Set 사용) 후 리스트로 변환
      final Set<String> uniqueNames = {};
      for (var item in data) {
        if (item['store_name'] != null) {
          uniqueNames.add(item['store_name'] as String);
        }
      }
      return uniqueNames.toList();
    } catch (e) {
      print("상호명 로드 실패: $e");
      return [];
    }
  }
}

