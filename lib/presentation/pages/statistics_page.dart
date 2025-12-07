import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart'; 
import 'package:intl/intl.dart';
import '../../data/models/transaction_model.dart';
import '../../data/repositories/transaction_repository.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  final TransactionRepository _repository = TransactionRepository();
  List<TransactionModel> _allTransactions = [];
  bool _isLoading = true;
  final currencyFormat = NumberFormat.currency(locale: 'ko_KR', symbol: '₩');
  
  // [NEW] 탭 선택 (0: 요약, 1: 카테고리, 2: 수입/지출)
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final data = await _repository.getTransactions();
    setState(() {
      _allTransactions = data;
      _isLoading = false;
    });
  }

  // 월별 합계 (그래프용) - 지출만
  Map<String, int> _getMonthlyTotals() {
    if (_allTransactions.isEmpty) return {};

    Map<String, int> totals = {};
    DateTime minDate = DateTime.now();
    DateTime maxDate = DateTime.now();

    // 지출만 필터링
    final expenses = _allTransactions.where((tx) => tx.transactionType == 'expense').toList();
    if (expenses.isEmpty) return {};

    for (var tx in expenses) {
      if (tx.date.isBefore(minDate)) minDate = tx.date;
      if (tx.date.isAfter(maxDate)) maxDate = tx.date;
    }

    DateTime current = DateTime(minDate.year, minDate.month, 1);
    DateTime end = DateTime(maxDate.year, maxDate.month, 1);

    while (current.isBefore(end) || current.isAtSameMomentAs(end)) {
      String key = DateFormat('yyyy-MM').format(current);
      totals[key] = 0;
      current = DateTime(current.year, current.month + 1, 1);
    }

    for (var tx in expenses) {
      String key = DateFormat('yyyy-MM').format(tx.date);
      if (totals.containsKey(key)) {
        totals[key] = totals[key]! + tx.amount;
      }
    }
    return totals;
  }

  // [Helper] 특정 기간의 합계 계산 (지출만)
  int _getTotalByMonth(DateTime date) {
    String key = DateFormat('yyyy-MM').format(date);
    int total = 0;
    for (var tx in _allTransactions) {
      if (tx.transactionType == 'expense' && DateFormat('yyyy-MM').format(tx.date) == key) {
        total += tx.amount;
      }
    }
    return total;
  }

  int _getTotalByYear(int year) {
    int total = 0;
    for (var tx in _allTransactions) {
      if (tx.transactionType == 'expense' && tx.date.year == year) {
        total += tx.amount;
      }
    }
    return total;
  }

  // [NEW] 카테고리별 합계 (지출만)
  Map<String, int> _getCategoryTotals() {
    Map<String, int> totals = {};
    for (var tx in _allTransactions) {
      if (tx.transactionType == 'expense' && tx.category != null) {
        final category = tx.category!;
        totals[category] = (totals[category] ?? 0) + tx.amount;
      }
    }
    return totals;
  }

  // [NEW] 수입/지출 합계
  Map<String, int> _getIncomeExpenseTotals() {
    int income = 0;
    int expense = 0;
    for (var tx in _allTransactions) {
      if (tx.transactionType == 'income') {
        income += tx.amount;
      } else {
        expense += tx.amount;
      }
    }
    return {'income': income, 'expense': expense};
  }

  // [NEW] 전년 동기 대비 (같은 월)
  Map<String, dynamic> _getYearOverYearComparison() {
    final now = DateTime.now();
    final thisMonth = _getTotalByMonth(now);
    final lastYearSameMonth = _getTotalByMonth(DateTime(now.year - 1, now.month, 1));
    
    int diff = thisMonth - lastYearSameMonth;
    double percent = lastYearSameMonth > 0 ? (diff / lastYearSameMonth) * 100 : 0;
    
    return {
      'thisMonth': thisMonth,
      'lastYearSameMonth': lastYearSameMonth,
      'diff': diff,
      'percent': percent,
    };
  }

  // [NEW] 연도별 비교 데이터
  Map<int, int> _getYearlyComparison() {
    Map<int, int> yearlyTotals = {};
    for (var tx in _allTransactions) {
      final year = tx.date.year;
      yearlyTotals[year] = (yearlyTotals[year] ?? 0) + tx.amount;
    }
    return yearlyTotals;
  }

  // [핵심 디자인] 증감률 뱃지 위젯 (디자인 복구 & 개선)
  Widget _buildTrendBadge(int current, int previous, String periodName) {
    if (previous == 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text("$periodName 데이터 없음", style: const TextStyle(color: Colors.white54, fontSize: 10)),
      );
    }

    int diff = current - previous;
    double percent = (diff / previous) * 100;
    
    bool isMore = diff > 0;
    String sign = isMore ? "▲" : "▼";
    Color textColor = isMore ? Colors.redAccent[100]! : Colors.greenAccent[100]!; // 더 쓰면 빨강, 덜 쓰면 초록
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1), // 반투명 배경 (사용자님이 좋아하셨던 거)
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "$sign ${percent.abs().toStringAsFixed(1)}%",
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 12),
          ),
          const SizedBox(width: 4),
          Text(
            isMore ? "더 씀" : "절약",
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monthlyTotals = _getMonthlyTotals();
    final sortedKeys = monthlyTotals.keys.toList()..sort();
    
    final now = DateTime.now();
    
    // 1. 월간 데이터
    final thisMonthTotal = _getTotalByMonth(now);
    final lastMonthTotal = _getTotalByMonth(DateTime(now.year, now.month - 1, 1));
    
    // 2. 연간 데이터
    final thisYearTotal = _getTotalByYear(now.year);
    final lastYearTotal = _getTotalByYear(now.year - 1);

    double maxY = 10000;
    if (monthlyTotals.isNotEmpty) {
       double maxVal = monthlyTotals.values.reduce((a, b) => a > b ? a : b).toDouble();
       if (maxVal > 0) maxY = maxVal * 1.2;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("통계 분석"),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // [NEW] 탭 선택
                Container(
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey[800] : Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      _buildTabButton(0, '요약', isDark),
                      _buildTabButton(1, '카테고리', isDark),
                      _buildTabButton(2, '수입/지출', isDark),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. 요약 카드 (좌우 분할 + 뱃지 디자인 적용)
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? Colors.blueGrey[900] : Colors.blueGrey[800],
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: isDark ? Colors.black.withOpacity(0.3) : Colors.blueGrey.withOpacity(0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 왼쪽: 이번 달
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("이번 달 지출", style: TextStyle(color: Colors.white70, fontSize: 14)),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      currencyFormat.format(thisMonthTotal),
                                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  // [디자인 복구된 뱃지]
                                  _buildTrendBadge(thisMonthTotal, lastMonthTotal, "지난달"),
                                ],
                              ),
                            ),
                            
                            // 구분선
                            Container(width: 1, height: 80, color: Colors.white12, margin: const EdgeInsets.symmetric(horizontal: 16)),

                            // 오른쪽: 올해
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("${now.year}년 전체", style: const TextStyle(color: Colors.white70, fontSize: 14)),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      currencyFormat.format(thisYearTotal),
                                      style: const TextStyle(color: Colors.greenAccent, fontSize: 22, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  // [디자인 복구된 뱃지] - 연단위 적용
                                  _buildTrendBadge(thisYearTotal, lastYearTotal, "작년"),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    // [NEW] 탭별 내용 표시
                    if (_selectedTab == 0) ...[
                      const SizedBox(height: 30),
                      Text(
                        "전체 기간 추이 (${sortedKeys.length}개월)",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 2. 그래프 영역
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        child: Container(
                          width: sortedKeys.length * 60.0, 
                          height: 300,
                          padding: const EdgeInsets.only(right: 20),
                          child: BarChart(
                            BarChartData(
                              alignment: BarChartAlignment.spaceAround,
                              maxY: maxY,
                              barTouchData: BarTouchData(
                                touchTooltipData: BarTouchTooltipData(
                                  getTooltipColor: (_) => Colors.blueGrey,
                                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                    String dateKey = sortedKeys[group.x.toInt()];
                                    return BarTooltipItem(
                                      "$dateKey\n${currencyFormat.format(rod.toY.toInt())}",
                                      const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                    );
                                  },
                                ),
                              ),
                              titlesData: FlTitlesData(
                                show: true,
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 30,
                                    getTitlesWidget: (value, meta) {
                                      if (value.toInt() >= 0 && value.toInt() < sortedKeys.length) {
                                        String date = sortedKeys[value.toInt()];
                                        String label = "${date.substring(2, 4)}.${date.substring(5, 7)}";
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 8.0),
                                          child: Text(
                                            label,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: isDark ? Colors.white70 : Colors.black87,
                                            ),
                                          ),
                                        );
                                      }
                                      return const Text('');
                                    },
                                  ),
                                ),
                                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              borderData: FlBorderData(show: false),
                              gridData: const FlGridData(show: false),
                              barGroups: sortedKeys.asMap().entries.map((entry) {
                                int index = entry.key;
                                String key = entry.value;
                                bool isThisMonth = key == DateFormat('yyyy-MM').format(now);
                                
                                return BarChartGroupData(
                                  x: index,
                                  barRods: [
                                    BarChartRodData(
                                      toY: monthlyTotals[key]!.toDouble(),
                                      color: isThisMonth ? Colors.blue : Colors.grey[300],
                                      width: 25,
                                      borderRadius: BorderRadius.circular(4),
                                      backDrawRodData: BackgroundBarChartRodData(
                                        show: true,
                                        toY: maxY,
                                        color: isDark ? Colors.grey[800] : Colors.grey[100],
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_selectedTab == 1) _buildCategoryChart(isDark),
                    if (_selectedTab == 2) _buildIncomeExpenseChart(isDark),
                  ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  // [NEW] 탭 버튼
  Widget _buildTabButton(int index, String label, bool isDark) {
    final isSelected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected 
                ? (isDark ? Colors.blueGrey[700] : Colors.blueGrey[600])
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected 
                  ? Colors.white 
                  : (isDark ? Colors.white70 : Colors.black87),
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  // [NEW] 카테고리별 파이차트
  Widget _buildCategoryChart(bool isDark) {
    final categoryTotals = _getCategoryTotals();
    if (categoryTotals.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(40.0),
        child: Center(
          child: Text(
            "카테고리별 데이터가 없습니다",
            style: TextStyle(color: isDark ? Colors.white70 : Colors.grey),
          ),
        ),
      );
    }

    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    final total = categoryTotals.values.reduce((a, b) => a + b);
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
      Colors.amber,
      Colors.cyan,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text(
          "카테고리별 지출 분석",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 250,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 60,
              sections: sortedCategories.asMap().entries.map((entry) {
                final index = entry.key;
                final amount = entry.value.value;
                final percentage = (amount / total) * 100;
                
                return PieChartSectionData(
                  value: amount.toDouble(),
                  title: '${percentage.toStringAsFixed(1)}%',
                  color: colors[index % colors.length],
                  radius: 80,
                  titleStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 20),
        // 범례
        ...sortedCategories.asMap().entries.map((entry) {
          final index = entry.key;
          final category = entry.value.key;
          final amount = entry.value.value;
          final percentage = (amount / total) * 100;
          
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: colors[index % colors.length],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    category,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                ),
                Text(
                  currencyFormat.format(amount),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${percentage.toStringAsFixed(1)}%)',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.grey,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // [NEW] 수입/지출 비교 차트
  Widget _buildIncomeExpenseChart(bool isDark) {
    final totals = _getIncomeExpenseTotals();
    final income = totals['income'] ?? 0;
    final expense = totals['expense'] ?? 0;
    final profit = income - expense;
    final yearOverYear = _getYearOverYearComparison();
    final yearlyData = _getYearlyComparison();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text(
          "수입/지출 분석",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        const SizedBox(height: 20),
        
        // 손익 요약 카드
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? Colors.blueGrey[900] : Colors.blueGrey[800],
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildIncomeExpenseItem('수입', income, Colors.green, isDark),
                  Container(width: 1, height: 50, color: Colors.white24),
                  _buildIncomeExpenseItem('지출', expense, Colors.red, isDark),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white24),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "순이익: ",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    currencyFormat.format(profit),
                    style: TextStyle(
                      color: profit >= 0 
                          ? Colors.green[300] 
                          : Colors.red[300],
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 30),
        
        // 전년 동기 대비
        if (yearOverYear['lastYearSameMonth']! > 0) ...[
          Text(
            "전년 동기 대비 (${DateTime.now().month}월)",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[800] : Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "작년 ${DateTime.now().month}월",
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.grey[700],
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(yearOverYear['lastYearSameMonth']),
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    Icon(
                      yearOverYear['diff']! >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
                      color: yearOverYear['diff']! >= 0 ? Colors.red : Colors.green,
                    ),
                    Text(
                      "${yearOverYear['percent']!.abs().toStringAsFixed(1)}%",
                      style: TextStyle(
                        color: yearOverYear['diff']! >= 0 ? Colors.red : Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      "올해 ${DateTime.now().month}월",
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.grey[700],
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(yearOverYear['thisMonth']),
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
        ],
        
        // 연도별 비교
        if (yearlyData.length > 1) ...[
          Text(
            "연도별 비교",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final sortedYears = yearlyData.keys.toList()..sort();
              final maxValue = yearlyData.values.reduce((a, b) => a > b ? a : b);
              
              return Container(
                height: 200,
                padding: const EdgeInsets.all(16),
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: maxValue.toDouble() * 1.2,
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => Colors.blueGrey,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          if (groupIndex >= 0 && groupIndex < sortedYears.length) {
                            final year = sortedYears[groupIndex];
                            return BarTooltipItem(
                              "$year년\n${currencyFormat.format(rod.toY.toInt())}",
                              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            );
                          }
                          return BarTooltipItem('', const TextStyle());
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            if (value.toInt() >= 0 && value.toInt() < sortedYears.length) {
                              final year = sortedYears[value.toInt()];
                              return Text(
                                year.toString(),
                                style: TextStyle(
                                  color: isDark ? Colors.white70 : Colors.black87,
                                  fontSize: 12,
                                ),
                              );
                            }
                            return const Text('');
                          },
                        ),
                      ),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(show: false),
                    barGroups: sortedYears.asMap().entries.map((entry) {
                      final index = entry.key;
                      final year = entry.value;
                      final amount = yearlyData[year] ?? 0;
                      
                      return BarChartGroupData(
                        x: index,
                        barRods: [
                          BarChartRodData(
                            toY: amount.toDouble(),
                            color: isDark ? Colors.blueGrey[700] : Colors.blueGrey,
                            width: 30,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  // [NEW] 수입/지출 아이템 위젯
  Widget _buildIncomeExpenseItem(String label, int amount, Color color, bool isDark) {
    return Column(
      children: [
        Icon(
          label == '수입' ? Icons.arrow_downward : Icons.arrow_upward,
          color: color,
          size: 24,
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          currencyFormat.format(amount),
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}