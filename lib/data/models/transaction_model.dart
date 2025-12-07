class TransactionModel {
  final String id;
  
  // ▼▼▼ [수정됨] 사용자 ID 추가 (보안/RLS용) ▼▼▼
  final String userId; 
  
  final DateTime date;
  final int amount;
  
  // ▼▼▼ [추가] 거래 유형: 'expense' 또는 'income' ▼▼▼
  final String transactionType; 
  
  final String storeName;
  final String? category;
  final String method;
  
  // ▼▼▼ [추가] 실제 돈이 오간 계좌/카드 ID ▼▼▼
  final String accountId; 
  
  // ▼▼▼ [추가] 결제 완료 여부 (미수금/미지급금 추적용) ▼▼▼
  final bool isPaid;
  
  final String? receiptUrl;
  final bool isTaxDeductible;
  final String? memo;
  final String? approvalNumber; 
  final String? cashReceiptType; 

  TransactionModel({
    required this.id,
    required this.userId,
    required this.date,
    required this.amount,
    required this.storeName,
    this.transactionType = 'expense', // 기본값은 지출
    required this.accountId,
    this.isPaid = true, // 기본값은 결제 완료
    this.category,
    this.method = '카드',
    this.receiptUrl,
    this.isTaxDeductible = true,
    this.memo,
    this.approvalNumber,
    this.cashReceiptType,
  });

  // --------------------------------------------------
  // Supabase -> Dart (fromJson)
  // --------------------------------------------------
  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? 'unknown',
      date: DateTime.tryParse(json['transaction_date'] ?? '') ?? DateTime.now(),
      amount: json['amount'] ?? 0,
      
      // ▼▼▼ [추가] JSON 키 이름에 맞게 필드 추가 ▼▼▼
      transactionType: json['transaction_type'] ?? 'expense', 
      accountId: json['account_id'] ?? 'unknown',
      isPaid: json['is_paid'] ?? true,
      
      storeName: json['store_name'] ?? '상호명 없음',
      category: json['category'],
      method: json['method'] ?? '카드',
      receiptUrl: json['receipt_image_url'],
      isTaxDeductible: json['is_tax_deductible'] ?? true,
      memo: json['memo'],
      approvalNumber: json['approval_number'],
      cashReceiptType: json['cash_receipt_type'],
    );
  }

  // --------------------------------------------------
  // Dart -> Supabase (toJson)
  // --------------------------------------------------
  Map<String, dynamic> toJson() {
    return {
      // ▼▼▼ [필수] RLS 검증 및 업데이트를 위해 user_id 추가 ▼▼▼
      'user_id': userId, 
      
      'transaction_date': date.toIso8601String(),
      'amount': amount,
      
      // ▼▼▼ [추가] 새로운 필드 추가 ▼▼▼
      'transaction_type': transactionType,
      'account_id': accountId,
      'is_paid': isPaid,
      
      'store_name': storeName,
      'category': category,
      'method': method,
      'receipt_image_url': receiptUrl,
      'is_tax_deductible': isTaxDeductible,
      'memo': memo,
      'approval_number': approvalNumber,
      'cash_receipt_type': cashReceiptType,
    };
  }
}