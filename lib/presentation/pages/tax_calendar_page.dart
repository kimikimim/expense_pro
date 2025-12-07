import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TaxCalendarPage extends StatefulWidget {
  const TaxCalendarPage({super.key});

  @override
  State<TaxCalendarPage> createState() => _TaxCalendarPageState();
}

class _TaxCalendarPageState extends State<TaxCalendarPage> {
  final _supabase = Supabase.instance.client;
  final ScrollController _scrollController = ScrollController();
  
  List<Map<String, dynamic>> _events = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTaxEvents();
  }

  @override
  void dispose() {
    _scrollController.dispose(); 
    super.dispose();
  }

  Future<void> _loadTaxEvents() async {
    setState(() => _isLoading = true);
    try {
      final userId = _supabase.auth.currentUser!.id;
      final currentYear = DateTime.now().year;

      final data = await _supabase
          .from('tax_events')
          .select()
          .eq('user_id', userId)
          .gte('due_date', '$currentYear-01-01') 
          .order('due_date', ascending: true);

      setState(() {
        _events = List<Map<String, dynamic>>.from(data);
        _isLoading = false;
      });

      _scrollToUpcomingEvent();
    } catch (e) {
      print("Error loading events: $e");
      setState(() => _isLoading = false);
    }
  }

  void _scrollToUpcomingEvent() {
    if (_events.isEmpty) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int targetIndex = _events.indexWhere((e) {
      final due = DateTime.parse(e['due_date']);
      return due.isAfter(today) || due.isAtSameMomentAs(today);
    });

    if (targetIndex != -1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          double offset = targetIndex * 85.0; 
          _scrollController.animateTo(
            offset,
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutQuart,
          );
        }
      });
    }
  }

  String _getDDay(String dateStr) {
    final target = DateTime.parse(dateStr);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(target.year, target.month, target.day);

    final diff = targetDate.difference(today).inDays;

    if (diff == 0) return "D-Day";
    if (diff > 0) return "D-$diff";
    return "종료";
  }

  @override
  Widget build(BuildContext context) {
    String title = "세무 일정";
    if (_events.isNotEmpty) {
      final startYear = DateTime.parse(_events.first['due_date']).year;
      final endYear = DateTime.parse(_events.last['due_date']).year;
      title = startYear == endYear ? "세무 일정 ($startYear)" : "세무 일정 ($startYear-$endYear)";
    }
    
    // [다크모드] 텍스트 색상
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white70 : Colors.grey;
    final dateColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _events.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(20),
                  itemCount: _events.length,
                  itemBuilder: (context, index) {
                    final event = _events[index];
                    final isLast = index == _events.length - 1;
                    return _buildTimelineItem(event, isLast, isDark, textColor, dateColor);
                  },
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.event_busy, size: 60, color: Colors.grey),
          const SizedBox(height: 16),
          const Text("예정된 일정이 없습니다.", style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("설정하러 가기"),
          )
        ],
      ),
    );
  }

  Widget _buildTimelineItem(Map<String, dynamic> event, bool isLast, bool isDark, Color textColor, Color dateColor) {
    final date = DateTime.parse(event['due_date']);
    final dDay = _getDDay(event['due_date']);
    final isUpcoming = !dDay.contains("종료"); 
    
    Color pointColor = isUpcoming ? Colors.blue : Colors.grey;
    if (event['type'] == 'vat' && isUpcoming) pointColor = Colors.redAccent; 

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 60, 
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  DateFormat('yy.MM.dd').format(date),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: isUpcoming ? dateColor : Colors.grey, // 다가오는 날짜는 진하게
                  ),
                ),
                Text(
                  DateFormat('E', 'ko_KR').format(date),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          
          const SizedBox(width: 12),

          Column(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: pointColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2), // 테두리 배경색과 일치
                  boxShadow: isUpcoming ? [
                    BoxShadow(color: pointColor.withOpacity(0.4), blurRadius: 6, spreadRadius: 2)
                  ] : [],
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: isDark ? Colors.grey[800] : Colors.grey[200], // 선 색상 조정
                  ),
                ),
            ],
          ),

          const SizedBox(width: 16),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  // [다크모드] 카드 배경색
                  color: isUpcoming 
                      ? (isDark ? Colors.blue.withOpacity(0.15) : Colors.blue.withOpacity(0.05)) 
                      : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isUpcoming 
                        ? Colors.blue.withOpacity(0.3) 
                        : (isDark ? Colors.grey[800]! : Colors.transparent)
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            event['title'], 
                            style: TextStyle(
                              fontWeight: FontWeight.bold, 
                              fontSize: 16,
                              color: isUpcoming ? dateColor : Colors.grey,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isUpcoming)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: pointColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              dDay,
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getTypeName(event['type']),
                      style: TextStyle(fontSize: 13, color: textColor), // 보조 텍스트 색상
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getTypeName(String type) {
    switch (type) {
      case 'vat': return '부가가치세';
      case 'income': return '종합소득세/법인세';
      case 'wht': return '원천세';
      case 'local': return '지방세 (면허/주민)';
      case 'car': return '자동차세';
      case 'property': return '재산세';
      case 'insure': return '4대보험';
      default: return '기타 세금';
    }
  }
}