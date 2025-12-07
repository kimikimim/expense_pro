import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart'; // [필수] 추가됨
import 'user_type_page.dart'; 
import 'signup_page.dart'; 
import 'home_page.dart'; // [필수] 추가됨

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  // 이메일 로그인
  Future<void> _signInWithEmail() async {
    setState(() => _isLoading = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      // 1. 로그인 시도
      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: email, 
        password: password
      );

      if (mounted && response.user != null) {
        // 2. 로그인 성공 시 페이지 분기 처리 (DB 확인)
        await _checkUserTypeAndRedirect(response.user!.id);
      }
      
    } on AuthException catch (e) {
      _showError("로그인 실패: 이메일이나 비밀번호를 확인해주세요.");
    } catch (e) {
      _showError("오류 발생: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // [핵심] DB 확인 후 이동할 페이지 결정
  Future<void> _checkUserTypeAndRedirect(String userId) async {
    try {
      // DB에서 user_type 조회
      final data = await Supabase.instance.client
          .from('profiles')
          .select('user_type')
          .eq('id', userId)
          .maybeSingle();

      if (data != null && data['user_type'] != null) {
        // 1. 이미 선택한 적이 있음 -> 로컬에 저장하고 홈으로!
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_type', data['user_type']);
        
        if (!mounted) return;

        Navigator.pushReplacement(
          context, 
          MaterialPageRoute(builder: (_) => const HomePage())
        );
      } else {
        // 2. 처음임(또는 선택 안함) -> 선택 화면으로!
        if (!mounted) return;

        Navigator.pushReplacement(
          context, 
          MaterialPageRoute(builder: (_) => const UserTypePage())
        );
      }
    } catch (e) {
      // 에러 나면 안전하게 선택 화면으로
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const UserTypePage()));
    }
  }

  // 카카오 로그인 (버튼만 있음)
  Future<void> _signInWithKakao() async {
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.kakao,
        redirectTo: 'io.supabase.flutter://login-callback/', 
      );
    } catch (e) {
      _showError("카카오 로그인 실패: $e");
    }
  }
  
  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_person, size: 80, color: Colors.blueGrey),
                const SizedBox(height: 24),
                const Text(
                  "환영합니다!",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                const SizedBox(height: 8),
                Text(
                  "로그인하고 나만의 장부를 관리하세요.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                ),
                const SizedBox(height: 48),

                TextField(
                  controller: _emailController,
                  style: const TextStyle(color: Colors.black87),
                  decoration: InputDecoration(
                    labelText: "이메일",
                    labelStyle: TextStyle(color: Colors.grey[700]),
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.email, color: Colors.blueGrey),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _passwordController,
                  style: const TextStyle(color: Colors.black87),
                  decoration: InputDecoration(
                    labelText: "비밀번호",
                    labelStyle: TextStyle(color: Colors.grey[700]),
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock, color: Colors.blueGrey),
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 32),

                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _signInWithEmail,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueGrey[800],
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 2,
                    ),
                    child: Text(_isLoading ? "로그인 중..." : "로그인", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
                
                const SizedBox(height: 20),
                
                // 회원가입 이동 버튼
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("계정이 없으신가요?", style: TextStyle(color: Colors.grey)),
                    TextButton(
                      onPressed: () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupPage()));
                      },
                      child: const Text("회원가입", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey)),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                const Row(children: [Expanded(child: Divider(color: Colors.grey)), Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text("또는", style: TextStyle(color: Colors.grey))), Expanded(child: Divider(color: Colors.grey))]),
                const SizedBox(height: 20),

                InkWell(
                  onTap: _signInWithKakao,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE500), 
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble, color: Colors.black87, size: 20),
                        SizedBox(width: 10),
                        Text("카카오로 3초 만에 시작하기", style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 15)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}