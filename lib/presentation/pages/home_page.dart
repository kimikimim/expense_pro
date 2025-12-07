import 'dart:math'; 
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; 
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; 
import 'package:flutter_riverpod/flutter_riverpod.dart'; 
import '../../data/models/transaction_model.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../common/utils/text_parser.dart';
import '../../common/utils/excel_service.dart'; 
import '../../common/providers/theme_provider.dart'; 
import 'camera_page.dart'; 
import 'add_transaction_page.dart'; 
import 'statistics_page.dart';
import 'login_page.dart'; 
import 'tax_setup_page.dart';
import 'invoice_page.dart';
import 'my_business_page.dart';
import 'tax_calendar_page.dart';
import 'tax_tips_page.dart'; 
import 'tax_faq_page.dart';  
import 'community_page.dart'; 
import 'settings_page.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final TransactionRepository _repository = TransactionRepository();
  
  // 원본 데이터
  List<TransactionModel> _transactions = [];
  // [NEW] 검색된 결과 데이터
  List<TransactionModel> _filteredTransactions = [];
  
  bool _isLoading = true;
  
  // [NEW] 검색 관련 상태
  bool _isSearching = false; 
  final TextEditingController _searchController = TextEditingController();
  
  // [NEW] 수입/지출 필터 상태
  String _transactionFilter = 'all'; // 'all', 'expense', 'income'

  final currencyFormat = NumberFormat.currency(locale: 'ko_KR', symbol: '₩');
  
  Map<String, dynamic>? _upcomingTaxEvent;
  
  String _todaysTip = "";
  final List<String> _taxTips = [
    "💡 경조사비는 청첩장만 있으면 건당 20만원까지 경비 인정돼요!",
    "💡 직원 식대, 회식비는 100% 경비 처리 가능합니다.",
    "💡 사업용 핸드폰 요금, 인터넷 비용도 잊지 말고 등록하세요!",
    "💡 지역화폐나 온누리상품권도 현금영수증 꼭 챙기세요.",
    "💡 차량 주유비, 수리비도 업무용이라면 경비가 됩니다.",
    "💡 거래처 선물은 '접대비'로 분류하세요.",
    "💡 사업 관련 도서 구입비, 교육비도 비용 처리가 됩니다.",
    "💡 대출 이자도 사업 관련이면 경비 처리 가능!",
    "💡 간이영수증은 3만원까지만! 넘으면 가산세 붙어요.",
    "💡 전기세, 수도세도 사업장 명의라면 부가세 환급 가능!",
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
    _todaysTip = _taxTips[Random().nextInt(_taxTips.length)];
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    final data = await _repository.getTransactions();
    
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    Map<String, dynamic>? taxEvent;
    try {
      final List<dynamic> response = await Supabase.instance.client
          .from('tax_events')
          .select()
          .gte('due_date', todayStr)
          .eq('is_paid', false)
          .order('due_date', ascending: true)
          .limit(1);

      if (response.isNotEmpty) {
        taxEvent = response.first as Map<String, dynamic>;
      }
    } catch (e) {
      print("세금 일정 로드 실패: $e");
    }

    if (mounted) {
      setState(() {
        _transactions = data;
        _filteredTransactions = data; // 초기엔 전체 보여주기
        _upcomingTaxEvent = taxEvent;
        _isLoading = false;
      });
      _applyTransactionFilter(); // 필터 적용
    }
  }

  // [NEW] 검색 로직
  void _runSearch(String keyword) {
    if (keyword.isEmpty) {
      _applyTransactionFilter();
      return;
    }

    setState(() {
      List<TransactionModel> baseList = _transactionFilter == 'all' 
          ? _transactions 
          : _transactions.where((tx) => tx.transactionType == _transactionFilter).toList();
      
      _filteredTransactions = baseList.where((tx) {
        final store = tx.storeName.toLowerCase();
        final category = (tx.category ?? '').toLowerCase();
        final memo = (tx.memo ?? '').toLowerCase();
        final searchLower = keyword.toLowerCase();

        return store.contains(searchLower) || 
               category.contains(searchLower) || 
               memo.contains(searchLower);
      }).toList();
    });
  }

  // [NEW] 검색 모드 토글
  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        // 검색 끄면 초기화
        _searchController.clear();
        _filteredTransactions = _transactions;
      }
    });
  }

  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("로그아웃"),
        content: const Text("정말 로그아웃 하시겠습니까?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("취소")),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("로그아웃", style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm != true) return;
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) => const LoginPage()), (route) => false);
  }

  void _showTaxEstimate() {
    // [수정] 검색된 결과 기준으로 계산 (필터링된 총액)
    int totalExpense = _calculateExpenseTotal();
    int savedTax = (totalExpense * 0.15).round(); 

    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        height: 300,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("💰 예상 절세 효과", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            const Text("현재 목록에 있는 경비 덕분에"), // 문구 살짝 변경
            const SizedBox(height: 8),
            Text("약 ${currencyFormat.format(savedTax)}원", style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.blue)),
            const SizedBox(height: 8),
            const Text("의 세금을 아끼셨어요! (추정치)", style: TextStyle(color: Colors.grey)),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey),
                child: const Text("확인", style: TextStyle(color: Colors.white)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Future<void> _pasteAndParse() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data == null || data.text == null) {
      _showSnackBar("복사된 내용이 없습니다.");
      return;
    }
    final parsedTx = TextParser.parse(data.text!);
    if (parsedTx != null) {
      _navigateToAddPage(initialData: parsedTx, isExistingRecord: false);
    } else {
      _showSnackBar("인식 실패: 결제 문자가 아니거나 형식이 다릅니다.");
    }
  }

  Future<void> _navigateToAddPage({TransactionModel? initialData, bool isExistingRecord = false, String? transactionType}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddTransactionPage(initialData: initialData, isExistingRecord: isExistingRecord),
      ),
    );
    if (result == true) _loadData(); 
  }

  // [NEW] 수입 입력 페이지로 이동
  Future<void> _navigateToAddIncomePage() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddTransactionPage(
          isExistingRecord: false,
          initialTransactionType: 'income', // 수입으로 시작
        ),
      ),
    );
    if (result == true) _loadData(); 
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 1)));
  }

  // [NEW] 수입/지출 필터 적용
  void _applyTransactionFilter() {
    setState(() {
      if (_transactionFilter == 'all') {
        _filteredTransactions = _transactions;
      } else {
        _filteredTransactions = _transactions.where((tx) => 
          tx.transactionType == _transactionFilter
        ).toList();
      }
    });
  }

  // [수정] 필터링된 리스트(_filteredTransactions) 사용
  Map<String, List<TransactionModel>> _groupTransactionsByDate() {
    final Map<String, List<TransactionModel>> grouped = {};
    for (var tx in _filteredTransactions) { // <-- 여기 변경됨
      final dateKey = DateFormat('yyyy-MM-dd').format(tx.date);
      if (grouped[dateKey] == null) grouped[dateKey] = [];
      grouped[dateKey]!.add(tx);
    }
    return grouped;
  }

  // [수정] 지출 합계 계산
  int _calculateExpenseTotal() {
    return _filteredTransactions
        .where((tx) => tx.transactionType == 'expense')
        .fold(0, (sum, item) => sum + item.amount);
  }

  // [NEW] 수입 합계 계산
  int _calculateIncomeTotal() {
    return _filteredTransactions
        .where((tx) => tx.transactionType == 'income')
        .fold(0, (sum, item) => sum + item.amount);
  }

  // [NEW] 손익 계산 (수입 - 지출)
  int _calculateProfit() {
    return _calculateIncomeTotal() - _calculateExpenseTotal();
  }

  Widget _buildTaxAlertBanner() {
    if (_upcomingTaxEvent == null) return const SizedBox.shrink(); 

    try {
      final dueDateStr = _upcomingTaxEvent!['due_date'];
      if (dueDateStr == null) return const SizedBox.shrink();

      final eventDate = DateTime.parse(dueDateStr);
      final today = DateTime.now();
      final dDay = DateTime(eventDate.year, eventDate.month, eventDate.day)
          .difference(DateTime(today.year, today.month, today.day)).inDays;

      String dDayText = dDay == 0 ? "D-Day" : "D-$dDay";
      if (dDay < 0) dDayText = "D+${dDay.abs()}";

      Color bgColor = dDay <= 7 ? Colors.redAccent.withOpacity(0.1) : Colors.blueAccent.withOpacity(0.1);
      Color textColor = dDay <= 7 ? Colors.redAccent : Colors.blueAccent;
      IconData icon = dDay <= 7 ? Icons.warning_amber_rounded : Icons.notifications_active_outlined;

      return GestureDetector(
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const TaxCalendarPage()));
        },
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: textColor.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Icon(icon, color: textColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _upcomingTaxEvent!['title'] ?? '세금 일정',
                      style: TextStyle(fontWeight: FontWeight.bold, color: textColor, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text("전체 일정 보기 >", style: TextStyle(color: textColor.withOpacity(0.8), fontSize: 12)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: textColor, borderRadius: BorderRadius.circular(20)),
                child: Text(dDayText, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      );
    } catch (e) {
      return const SizedBox.shrink();
    }
  }

  Widget _buildTipCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor, 
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TaxTipsPage())),
            child: Row(
              children: [
                const Icon(Icons.lightbulb, color: Colors.amber, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("오늘의 절세 꿀팁", style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(_todaysTip, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
              ],
            ),
          ),
          
          const Divider(height: 24),

          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TaxFaqPage())),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.live_help_outlined, color: Colors.indigo, size: 20),
                    SizedBox(width: 12),
                    Text("세무사님, 이게 궁금해요! (Q&A)", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  ],
                ),
                Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunityBanner() {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CommunityPage())),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green.withOpacity(0.3)),
        ),
        child: const Row(
          children: [
            Icon(Icons.forest, color: Colors.green, size: 24),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("사장님 대나무숲", style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.bold)),
                  SizedBox(height: 2),
                  Text("혼자 고민하지 말고 여기서 이야기해요!", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)), 
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 14, color: Colors.green),
          ],
        ),
      ),
    );
  }

  // [NEW] 필터 칩 위젯
  Widget _buildFilterChip(String label, String value) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected = _transactionFilter == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _transactionFilter = value;
        });
        _applyTransactionFilter();
      },
      selectedColor: isDark ? Colors.blueGrey[800] : Colors.blueGrey[700],
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected 
            ? Colors.white 
            : (isDark ? Colors.white70 : Colors.black87),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      backgroundColor: isDark ? Colors.grey[800] : Colors.grey[200],
    );
  }

  // [NEW] 요약 카드 (수입/지출/손익)
  Widget _buildSummaryCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final incomeTotal = _calculateIncomeTotal();
    final expenseTotal = _calculateExpenseTotal();
    final profit = _calculateProfit();
    
    final cardColor = isDark ? Colors.blueGrey[900] : Colors.blueGrey[800];
    final textColor = isDark ? Colors.white70 : Colors.white70;
    final dividerColor = isDark ? Colors.white24 : Colors.white30;
    final buttonBgColor = isDark ? Colors.white12 : Colors.white24;
    
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor, 
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isDark 
                ? Colors.black.withOpacity(0.3) 
                : Colors.blueGrey.withOpacity(0.3), 
            blurRadius: 10, 
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("이번 달 손익", style: TextStyle(color: textColor, fontSize: 14)),
              InkWell(
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const StatisticsPage()));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: buttonBgColor, 
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.bar_chart, color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                      Text("분석", style: TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),
              )
            ],
          ),
          const SizedBox(height: 12),
          // 손익
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("순이익", style: TextStyle(color: textColor, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(profit),
                      style: TextStyle(
                        color: profit >= 0 
                            ? (isDark ? Colors.green[300] : Colors.green[600])
                            : (isDark ? Colors.red[300] : Colors.red[600]),
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: dividerColor),
          const SizedBox(height: 12),
          // 수입/지출 상세
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.arrow_downward, 
                          color: isDark ? Colors.green[300] : Colors.green[600], 
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text("수입", style: TextStyle(color: textColor, fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(incomeTotal),
                      style: TextStyle(
                        color: isDark ? Colors.green[300] : Colors.green[600],
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.arrow_upward, 
                          color: isDark ? Colors.red[300] : Colors.red[600], 
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text("지출", style: TextStyle(color: textColor, fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(expenseTotal),
                      style: TextStyle(
                        color: isDark ? Colors.red[300] : Colors.red[600],
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    final isDark = ref.watch(themeProvider) == ThemeMode.dark;
    
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Colors.blueGrey[900],
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'BizExpense',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '비즈니스 경비 관리',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: Icon(
              isDark ? Icons.light_mode : Icons.dark_mode,
              color: isDark ? Colors.yellow : Colors.grey,
            ),
            title: Text(isDark ? '라이트 모드' : '다크 모드'),
            onTap: () {
              ref.read(themeProvider.notifier).toggleTheme(!isDark);
              Navigator.pop(context);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.file_download, color: Colors.green),
            title: const Text('엑셀로 내보내기'),
            subtitle: const Text('일반 거래내역'),
            onTap: () async {
              Navigator.pop(context);
              if (_transactions.isEmpty) {
                _showSnackBar("내보낼 데이터가 없습니다.");
                return;
              }
              await ExcelService().exportToExcel(_filteredTransactions);
            },
          ),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet, color: Colors.indigo),
            title: const Text('세무 정산용 엑셀'),
            subtitle: const Text('국세청 전자신고용'),
            onTap: () async {
              Navigator.pop(context);
              if (_transactions.isEmpty) {
                _showSnackBar("내보낼 데이터가 없습니다.");
                return;
              }
              await ExcelService().exportForAccounting(_filteredTransactions);
            },
          ),
          ListTile(
            leading: const Icon(Icons.description, color: Colors.indigo),
            title: const Text('견적서 발행'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const InvoicePage()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.bar_chart, color: Colors.blue),
            title: const Text('통계 분석'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const StatisticsPage()));
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings, color: Colors.grey),
            title: const Text('설정'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage()));
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('로그아웃'),
            onTap: () {
              Navigator.pop(context);
              _signOut();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groupedData = _groupTransactionsByDate();
    final dateKeys = groupedData.keys.toList()..sort((a, b) => b.compareTo(a));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: _buildDrawer(),
      appBar: AppBar(
        // [NEW] 검색 모드에 따라 타이틀 변경
        title: _isSearching 
            ? Builder(
                builder: (context) {
                  final isDark = Theme.of(context).brightness == Brightness.dark;
                  return TextField(
                    controller: _searchController,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: "상호명, 메모, 카테고리 검색...",
                      border: InputBorder.none,
                      hintStyle: TextStyle(
                        color: isDark ? Colors.grey[400] : Colors.grey,
                      ),
                    ),
                    style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor),
                    onChanged: _runSearch,
                  );
                },
              )
            : const Text("BizExpense", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
        actions: [
          // 검색 버튼만 AppBar에 유지
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: _toggleSearch,
          ),
        ],
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded( 
                  child: ListView(
                    children: [
                       // 검색 중일 때는 배너 숨기고 싶으면 여기 조건문 추가 가능
                       if (!_isSearching) ...[
                         _buildTaxAlertBanner(), 
                         _buildTipCard(),  
                         _buildCommunityBanner(),
                       ],

                       // [NEW] 수입/지출 필터 탭
                       if (!_isSearching)
                         Container(
                           margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                           child: Row(
                             children: [
                               _buildFilterChip('전체', 'all'),
                               const SizedBox(width: 8),
                               _buildFilterChip('수입', 'income'),
                               const SizedBox(width: 8),
                               _buildFilterChip('지출', 'expense'),
                             ],
                           ),
                         ),

                       // [수정] 상단 총액 카드 (수입/지출/손익 구분)
                       if (!_isSearching) _buildSummaryCard(),
                       if (_isSearching)
                         Builder(
                           builder: (context) {
                             final isDark = Theme.of(context).brightness == Brightness.dark;
                             final cardColor = isDark ? Colors.blueGrey[900] : Colors.blueGrey[800];
                             final textColor = isDark ? Colors.white70 : Colors.white70;
                             
                             return Container(
                               margin: const EdgeInsets.all(16),
                               padding: const EdgeInsets.all(20),
                               decoration: BoxDecoration(
                                 color: cardColor, 
                                 borderRadius: BorderRadius.circular(16),
                                 boxShadow: [
                                   BoxShadow(
                                     color: isDark 
                                         ? Colors.black.withOpacity(0.3) 
                                         : Colors.blueGrey.withOpacity(0.3), 
                                     blurRadius: 10, 
                                     offset: const Offset(0, 4),
                                   ),
                                 ],
                               ),
                               child: Column(
                                 crossAxisAlignment: CrossAxisAlignment.start,
                                 children: [
                                   Text("검색 결과 합계", style: TextStyle(color: textColor, fontSize: 14)),
                                   const SizedBox(height: 8),
                                   Text(
                                     currencyFormat.format(_calculateExpenseTotal() + _calculateIncomeTotal()),
                                     style: TextStyle(
                                       color: Colors.white, 
                                       fontSize: 28, 
                                       fontWeight: FontWeight.bold,
                                     ),
                                   ),
                                 ],
                               ),
                             );
                           },
                         ),

                      // 5. 예상 절세 배너 (검색 결과 기준)
                      GestureDetector(
                        onTap: _showTaxEstimate,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.blue.withOpacity(0.3)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.calculate, color: Colors.blue),
                              SizedBox(width: 8),
                              Text("이만큼 쓰면 얼마 아낄까?", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                              Spacer(),
                              Icon(Icons.arrow_forward_ios, size: 14, color: Colors.blue),
                            ],
                          ),
                        ),
                      ),

                      // 6. 리스트 (필터링된 데이터)
                      if (_filteredTransactions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Center(child: Text(_isSearching ? "검색 결과가 없습니다." : "내역이 없습니다.")),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: dateKeys.length,
                          itemBuilder: (context, index) {
                            final dateKey = dateKeys[index];
                            final dayTransactions = groupedData[dateKey]!;
                            final dateObj = DateTime.parse(dateKey);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                                  child: Text(
                                    DateFormat('MM월 dd일 (E)', 'ko_KR').format(dateObj),
                                    style: TextStyle(
                                      color: isDark ? Colors.blueGrey[200] : Colors.blueGrey[600], 
                                      fontSize: 14, fontWeight: FontWeight.bold
                                    ),
                                  ),
                                ),
                                ...dayTransactions.map((tx) {
                                  final isIncome = tx.transactionType == 'income';
                                  final isDark = Theme.of(context).brightness == Brightness.dark;
                                  
                                  return Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).cardColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isIncome 
                                            ? (isDark 
                                                ? Colors.green.withOpacity(0.4) 
                                                : Colors.green.withOpacity(0.3))
                                            : Colors.transparent,
                                        width: 1,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: isDark 
                                              ? Colors.black.withOpacity(0.1) 
                                              : Colors.black.withOpacity(0.03), 
                                          blurRadius: 4, 
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: ListTile(
                                      onTap: () {
                                        _navigateToAddPage(initialData: tx, isExistingRecord: true);
                                      },
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                      leading: CircleAvatar(
                                        backgroundColor: isIncome 
                                            ? (isDark ? Colors.green[900] : Colors.green[50])
                                            : (tx.receiptUrl != null 
                                                ? (isDark ? Colors.blue[900] : Colors.blue[50]) 
                                                : (isDark ? Colors.grey[800] : Colors.grey[200])),
                                        child: Icon(
                                          isIncome 
                                              ? Icons.arrow_downward
                                              : (tx.receiptUrl != null ? Icons.receipt_long : Icons.edit_note),
                                          color: isIncome 
                                              ? (isDark ? Colors.green[300] : Colors.green[700])
                                              : (tx.receiptUrl != null 
                                                  ? (isDark ? Colors.blue[300] : Colors.blue[700])
                                                  : (isDark ? Colors.grey[400] : Colors.grey)),
                                          size: 20,
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          if (isIncome)
                                            Container(
                                              margin: const EdgeInsets.only(right: 6),
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isDark ? Colors.green[800] : Colors.green[100],
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                "수입",
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: isDark ? Colors.green[300] : Colors.green[700],
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          Expanded(
                                            child: Text(
                                              tx.storeName, 
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold, 
                                                fontSize: 16,
                                                color: isDark ? Colors.white : Colors.black87,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 2),
                                          Text(
                                            "${tx.category ?? '미분류'} • ${tx.method}", 
                                            style: TextStyle(
                                              fontSize: 12, 
                                              color: isDark ? Colors.grey[400] : Colors.grey,
                                            ),
                                          ),
                                          if (tx.memo != null && tx.memo!.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2), 
                                              child: Text(
                                                "📝 ${tx.memo}", 
                                                style: TextStyle(
                                                  fontSize: 11, 
                                                  color: isDark ? Colors.blueGrey[400] : Colors.blueGrey,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      trailing: Text(
                                        isIncome ? '+${currencyFormat.format(tx.amount)}' : currencyFormat.format(tx.amount),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: isIncome 
                                              ? (isDark ? Colors.green[300] : Colors.green[600])
                                              : (isDark ? Colors.white : Colors.black87),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 검색 중 아닐 때만 플로팅 버튼 표시 (화면 가림 방지)
          if (!_isSearching) ...[
            FloatingActionButton.small(
              heroTag: 'camera_btn',
              onPressed: () async {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => const CameraPage()));
                if (result != null && result is TransactionModel) {
                  _navigateToAddPage(initialData: result, isExistingRecord: false);
                } else {
                  _loadData();
                }
              },
              backgroundColor: Colors.white, foregroundColor: Colors.black, child: const Icon(Icons.camera_alt),
            ),
            const SizedBox(height: 10),
            FloatingActionButton.small(
              heroTag: 'manual_btn',
              onPressed: () => _navigateToAddPage(isExistingRecord: false), 
              backgroundColor: Colors.white, foregroundColor: Colors.black, child: const Icon(Icons.edit),
            ),
            const SizedBox(height: 10),
            FloatingActionButton.small(
              heroTag: 'income_btn',
              onPressed: () => _navigateToAddIncomePage(), 
              backgroundColor: Colors.green, foregroundColor: Colors.white, child: const Icon(Icons.arrow_downward),
            ),
            const SizedBox(height: 10),
            FloatingActionButton.extended(
              heroTag: 'paste_btn',
              onPressed: _pasteAndParse,
              label: const Text("문자 붙여넣기"), icon: const Icon(Icons.paste),
              backgroundColor: Colors.blueGrey[800], foregroundColor: Colors.white,
            ),
          ]
        ],
      ),
    );
  }
}