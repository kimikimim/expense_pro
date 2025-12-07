import 'dart:io';
import 'package:flutter/foundation.dart'; // kIsWeb 확인용
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../data/models/transaction_model.dart';
import '../../common/utils/receipt_service.dart';
import 'add_transaction_page.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  final ImagePicker _picker = ImagePicker();
  final TransactionRepository _repository = TransactionRepository();
  
  XFile? _pickedFile;
  bool _isUploading = false;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? photo = await _picker.pickImage(source: source, imageQuality: 50);
      if (photo != null) {
        setState(() {
          _pickedFile = photo;
        });
      }
    } catch (e) {
      print("카메라 에러: $e");
    }
  }

  // [수정됨] 웹에서도 작동하도록 변경
  Future<void> _processReceipt() async {
    if (_pickedFile == null) return;
    
    // [삭제됨] if (kIsWeb) { ... return; } <-- 이 부분을 없앴습니다!

    setState(() { _isUploading = true; });

    try {
      // 1. [병렬 처리] 이미지 업로드 + AI 분석
      // ReceiptService.analyzeReceipt가 이제 XFile을 받으므로 바로 넘깁니다.
      final results = await Future.wait([
        _repository.uploadReceiptImage(_pickedFile!), 
        ReceiptService.analyzeReceipt(_pickedFile!), // XFile 그대로 전달
      ]);

      final String? uploadedUrl = results[0] as String?;
      final TransactionModel? analyzedData = results[1] as TransactionModel?;

      setState(() { _isUploading = false; });

      if (analyzedData != null && uploadedUrl != null) {
        final finalData = TransactionModel(
          id: analyzedData.id,
          userId: analyzedData.userId,
          date: analyzedData.date,
          amount: analyzedData.amount,
          storeName: analyzedData.storeName,
          category: analyzedData.category,
          memo: analyzedData.memo,
          method: analyzedData.method,
          receiptUrl: uploadedUrl,
          
          // ▼▼▼ [오류 수정 및 필수 필드 추가] ▼▼▼
          cashReceiptType: analyzedData.cashReceiptType, // result -> analyzedData 로 수정
          accountId: 'OCR_Receipt',
          transactionType: analyzedData.transactionType, // 분석 결과에서 유형 가져오기
          isPaid: analyzedData.isPaid,                  // 분석 결과에서 결제 상태 가져오기
        );

        if (mounted) {
            Navigator.pop(context, finalData);
        }
      } else {
        throw Exception("분석 또는 업로드 실패");
      }

    } catch (e) {
      print("에러 발생: $e");
      setState(() { _isUploading = false; });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("분석 실패. 다시 시도하거나 수동으로 입력해주세요.")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("영수증 촬영")),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  color: Colors.grey[200],
                  child: _pickedFile == null
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.camera_alt, size: 50, color: Colors.grey),
                            SizedBox(height: 10),
                            Text("영수증을 찍어주세요"),
                          ],
                        )
                      : _buildImage(),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(20),
                color: Colors.white,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildButton(Icons.camera, "촬영", () => _pickImage(ImageSource.camera)),
                    _buildButton(Icons.photo, "앨범", () => _pickImage(ImageSource.gallery)),
                  ],
                ),
              ),
              if (_pickedFile != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isUploading ? null : _processReceipt,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueGrey[800],
                        foregroundColor: Colors.white,
                      ),
                      child: Text(_isUploading ? "AI 분석 중..." : "이 영수증 분석하기"),
                    ),
                  ),
                ),
            ],
          ),
          if (_isUploading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(child: CircularProgressIndicator(color: Colors.white)),
            ),
        ],
      ),
    );
  }

  Widget _buildImage() {
    if (kIsWeb) {
      // 웹에서는 XFile의 path가 blob URL이라서 NetworkImage로 읽어야 함
      return Image.network(_pickedFile!.path, fit: BoxFit.contain);
    } else {
      return Image.file(File(_pickedFile!.path), fit: BoxFit.contain);
    }
  }

  Widget _buildButton(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.blueGrey[50],
            child: Icon(icon, color: Colors.blueGrey[800], size: 30),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}