import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/transaction_model.dart';
import '../../data/repositories/transaction_repository.dart';

class BackupService {
  final TransactionRepository _repository = TransactionRepository();
  final SupabaseClient _supabase = Supabase.instance.client;

  // [NEW] 자동 백업 (Supabase에 백업 데이터 저장)
  Future<bool> autoBackup() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return false;

      final transactions = await _repository.getTransactions();
      final backupData = {
        'user_id': userId,
        'backup_data': jsonEncode(transactions.map((t) => t.toJson()).toList()),
        'backup_date': DateTime.now().toIso8601String(),
        'transaction_count': transactions.length,
      };

      // 백업 테이블에 저장 (백업 이력 관리)
      await _supabase.from('backups').insert(backupData);

      // 최신 백업 날짜 저장 (SharedPreferences)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_backup_date', DateTime.now().toIso8601String());

      return true;
    } catch (e) {
      print("자동 백업 실패: $e");
      return false;
    }
  }

  // [NEW] 백업 파일 생성 (로컬 저장용)
  Future<String?> createBackupFile() async {
    try {
      final transactions = await _repository.getTransactions();
      final backupData = {
        'version': '1.0',
        'backup_date': DateTime.now().toIso8601String(),
        'transaction_count': transactions.length,
        'transactions': transactions.map((t) => t.toJson()).toList(),
      };

      final jsonString = jsonEncode(backupData);
      return jsonString;
    } catch (e) {
      print("백업 파일 생성 실패: $e");
      return null;
    }
  }

  // [NEW] 백업 복원
  Future<bool> restoreFromBackup(String backupJson) async {
    try {
      final backupData = jsonDecode(backupJson);
      final transactionsData = backupData['transactions'] as List;

      // 복원할 데이터를 트랜잭션으로 변환
      final transactions = transactionsData.map((json) {
        // JSON을 TransactionModel로 변환
        // 주의: 실제 구현에서는 모델의 fromJson을 사용해야 함
        return TransactionModel(
          id: json['id'] ?? '',
          userId: json['user_id'] ?? '',
          date: DateTime.parse(json['transaction_date'] ?? DateTime.now().toIso8601String()),
          amount: json['amount'] ?? 0,
          storeName: json['store_name'] ?? '',
          category: json['category'],
          method: json['method'] ?? '카드',
          receiptUrl: json['receipt_image_url'],
          isTaxDeductible: json['is_tax_deductible'] ?? true,
          memo: json['memo'],
          approvalNumber: json['approval_number'],
          cashReceiptType: json['cash_receipt_type'],
          transactionType: json['transaction_type'] ?? 'expense',
          accountId: json['account_id'] ?? 'unknown',
          isPaid: json['is_paid'] ?? true,
        );
      }).toList();

      // 기존 데이터 삭제 후 복원 (실제로는 더 안전한 방법 권장)
      for (var tx in transactions) {
        await _repository.addTransaction(tx);
      }

      return true;
    } catch (e) {
      print("복원 실패: $e");
      return false;
    }
  }

  // [NEW] 마지막 백업 날짜 가져오기
  Future<DateTime?> getLastBackupDate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dateString = prefs.getString('last_backup_date');
      if (dateString == null) return null;
      return DateTime.parse(dateString);
    } catch (e) {
      return null;
    }
  }

  // [NEW] 백업 이력 가져오기
  Future<List<Map<String, dynamic>>> getBackupHistory() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return [];

      final response = await _supabase
          .from('backups')
          .select()
          .eq('user_id', userId)
          .order('backup_date', ascending: false)
          .limit(10);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print("백업 이력 조회 실패: $e");
      return [];
    }
  }
}

