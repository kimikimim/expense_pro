import 'dart:typed_data'; // [중요] Uint8List 사용을 위해 추가
import 'package:excel/excel.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import '../../data/models/transaction_model.dart';

class ExcelService {
  Future<void> exportToExcel(List<TransactionModel> transactions) async {
    // 1. 엑셀 파일 생성
    var excel = Excel.createExcel();
    String sheetName = '거래내역';
    excel.rename('Sheet1', sheetName);
    Sheet sheet = excel[sheetName];

    // 2. 헤더 만들기 (수입/지출 구분 추가)
    List<String> headers = ['구분', '날짜', '상호명', '금액', '카테고리', '결제수단', '승인번호', '부가세공제', '메모', '영수증'];
    sheet.appendRow(headers.map((e) => TextCellValue(e)).toList());

    // 3. 데이터 채우기
    final dateFormat = DateFormat('yyyy-MM-dd');

    for (var tx in transactions) {
      List<CellValue> row = [
        TextCellValue(tx.transactionType == 'income' ? '수입' : '지출'),
        TextCellValue(dateFormat.format(tx.date)),
        TextCellValue(tx.storeName),
        IntCellValue(tx.amount),
        TextCellValue(tx.category ?? ''),
        TextCellValue(tx.method),
        TextCellValue(tx.approvalNumber ?? ''),
        TextCellValue(tx.isTaxDeductible ? 'O' : 'X'),
        TextCellValue(tx.memo ?? ''),
        TextCellValue(tx.receiptUrl != null ? 'O' : 'X'),
      ];
      sheet.appendRow(row);
    }

    // 4. 수입/지출 합계 행 추가
    int totalIncome = transactions.where((t) => t.transactionType == 'income').fold(0, (sum, t) => sum + t.amount);
    int totalExpense = transactions.where((t) => t.transactionType == 'expense').fold(0, (sum, t) => sum + t.amount);
    int profit = totalIncome - totalExpense;

    sheet.appendRow([TextCellValue('')]); // 빈 행
    sheet.appendRow([
      TextCellValue('합계'),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('수입 합계'),
      TextCellValue(''),
      TextCellValue(''),
      IntCellValue(totalIncome),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('지출 합계'),
      TextCellValue(''),
      TextCellValue(''),
      IntCellValue(totalExpense),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('순이익'),
      TextCellValue(''),
      TextCellValue(''),
      IntCellValue(profit),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
    ]);

    // 5. 데이터 인코딩
    var fileBytes = excel.save();
    if (fileBytes == null) return;

    // 파일 이름 지정
    final String fileName = '거래내역_${DateFormat('yyMMdd_HHmm').format(DateTime.now())}.xlsx';

    // [수정됨] 6. List<int> -> Uint8List 변환 후 공유
    final xFile = XFile.fromData(
      Uint8List.fromList(fileBytes),
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      name: fileName,
    );

    await Share.shareXFiles([xFile], text: '거래 내역 엑셀 파일입니다.');
  }

  // [NEW] 회계용 엑셀 파일 (국세청 전자신고 형식)
  Future<void> exportForAccounting(List<TransactionModel> transactions) async {
    var excel = Excel.createExcel();
    String sheetName = '세무정산자료';
    excel.rename('Sheet1', sheetName);
    Sheet sheet = excel[sheetName];

    // 국세청 신고용 헤더
    List<String> headers = ['거래일자', '공급가액', '부가세액', '합계금액', '거래처명', '카테고리', '결제수단', '승인번호', '비고'];
    sheet.appendRow(headers.map((e) => TextCellValue(e)).toList());

    final dateFormat = DateFormat('yyyyMMdd');

    // 지출만 필터링 (세무 신고용)
    final expenses = transactions.where((t) => t.transactionType == 'expense' && t.isTaxDeductible).toList();

    for (var tx in expenses) {
      int supplyAmount = (tx.amount / 1.1).round(); // 공급가액 (부가세 제외)
      int taxAmount = tx.amount - supplyAmount; // 부가세액

      List<CellValue> row = [
        TextCellValue(dateFormat.format(tx.date)),
        IntCellValue(supplyAmount),
        IntCellValue(taxAmount),
        IntCellValue(tx.amount),
        TextCellValue(tx.storeName),
        TextCellValue(tx.category ?? ''),
        TextCellValue(tx.method),
        TextCellValue(tx.approvalNumber ?? ''),
        TextCellValue(tx.memo ?? ''),
      ];
      sheet.appendRow(row);
    }

    var fileBytes = excel.save();
    if (fileBytes == null) return;

    final String fileName = '세무정산자료_${DateFormat('yyyyMMdd').format(DateTime.now())}.xlsx';
    final xFile = XFile.fromData(
      Uint8List.fromList(fileBytes),
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      name: fileName,
    );

    await Share.shareXFiles([xFile], text: '세무 정산용 엑셀 파일입니다.');
  }
}