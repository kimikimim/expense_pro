import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'home_page.dart';
import 'login_page.dart';

class UserTypePage extends StatefulWidget {
  const UserTypePage({super.key});

  @override
  State<UserTypePage> createState() => _UserTypePageState();
}

class _UserTypePageState extends State<UserTypePage> {
  String? _selectedMainType;
  bool _isSaving = false; // 저장 중 로딩 표시용

  // [핵심 수정] 폰 저장 + DB 저장 동시에 수행
  Future<void> _saveTypeAndGoHome(String type) async {
    setState(() => _isSaving = true);
    
    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;

      // 1. 내 폰에 저장 (빠른 실행용)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_type', type);

      // 2. DB에 영구 저장 (계정 연동용)
      if (user != null) {
        await supabase.from('profiles').upsert({
          'id': user.id,
          'user_type': type, // DB에 타입 저장
          'updated_at': DateTime.now().toIso8601String(),
        });
      }

      if (!mounted) return;

      // 3. 홈 화면으로 이동
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomePage()),
      );
    } catch (e) {
      print("저장 에러: $e");
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("설정 저장 중 오류가 발생했습니다.")));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // ... (UI 코드는 기존과 동일하지만, 버튼 누를 때 _isSaving 체크 추가)
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout, size: 18, color: Colors.grey),
            label: const Text("로그아웃", style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: _isSaving 
              ? const Center(child: CircularProgressIndicator()) // 저장 중이면 뺑뺑이
              : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.account_balance_wallet, size: 80, color: Colors.blueGrey),
              const SizedBox(height: 24),
              const Text(
                "BizExpense",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              Text(
                "사용 용도를 선택해주세요.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey[700]),
              ),
              const SizedBox(height: 60),

              // 1. 개인용
              _buildTypeCard(
                icon: Icons.person,
                title: "개인용",
                subtitle: "생활비, 용돈 관리",
                isSelected: false,
                onTap: () => _saveTypeAndGoHome('personal'),
              ),
              
              const SizedBox(height: 16),

              // 2. 사업자용
              _buildTypeCard(
                icon: Icons.store,
                title: "사업자용",
                subtitle: "경비 처리, 세금 관리",
                isSelected: _selectedMainType == 'business',
                onTap: () {
                  setState(() {
                    _selectedMainType = _selectedMainType == 'business' ? null : 'business';
                  });
                },
              ),

              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: _selectedMainType == 'business' ? 140 : 0,
                curve: Curves.easeInOut,
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16, left: 16, right: 16),
                    child: Column(
                      children: [
                        _buildSubButton("👤 개인사업자", () => _saveTypeAndGoHome('business_individual')),
                        const SizedBox(height: 12),
                        _buildSubButton("🏢 법인사업자", () => _saveTypeAndGoHome('business_corporate')),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeCard({required IconData icon, required String title, required String subtitle, required bool isSelected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blueGrey[50] : Colors.white,
          border: Border.all(color: isSelected ? Colors.blueGrey : Colors.grey.shade400, width: isSelected ? 2 : 1),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [if (!isSelected) BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.blueGrey.withOpacity(0.1), shape: BoxShape.circle), child: Icon(icon, color: Colors.blueGrey[800], size: 28)),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)), const SizedBox(height: 4), Text(subtitle, style: TextStyle(fontSize: 14, color: Colors.grey[700]))])),
            Icon(isSelected ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_right, color: isSelected ? Colors.blueGrey : Colors.grey[600]),
          ],
        ),
      ),
    );
  }

  Widget _buildSubButton(String text, VoidCallback onTap) {
    return SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: onTap, style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey[800], foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 2), child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))));
  }
}