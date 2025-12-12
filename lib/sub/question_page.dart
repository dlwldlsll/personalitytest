import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:personalitytest/detail/detail_page.dart';

class QuestionPage extends StatefulWidget {
  final Map<String, dynamic> question;
  const QuestionPage({super.key, required this.question});

  @override
  State<StatefulWidget> createState() => _QuestionPage();
}

class _QuestionPage extends State<QuestionPage> {
  late final String title;
  int? selectedOption;

  // 색상 통일 (포인트용 진한 하늘색)
  static const Color pointBlue = Color(0xFF4A90E2);
  static const Color lightBlue = Color(0xFFE3F2FD);
  static const Color iconBlue = Color(0xFF7DB6FF);

  @override
  void initState() {
    super.initState();
    title = widget.question['title'] as String;
  }

  @override
  Widget build(BuildContext context) {
    final List<dynamic> selects = widget.question['selects'] as List<dynamic>;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // 질문 카드 + 아이콘
            Card(
              elevation: 0,
              color: lightBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline,
                      color: iconBlue,
                      size: 25,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.question['question'] as String,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // 선택지
            Expanded(
              child: ListView.builder(
                itemCount: selects.length,
                itemBuilder: (context, index) {
                  return RadioListTile<int>(
                    activeColor: pointBlue, // ✅ 선택 동그라미 진한 색
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    title: Text(
                      selects[index].toString(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    value: index,
                    groupValue: selectedOption,
                    onChanged: (int? value) {
                      setState(() {
                        selectedOption = value;
                      });
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // 성격 보기 버튼 (색 통일)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: pointBlue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  disabledForegroundColor: Colors.grey.shade600,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  elevation: 2,
                ),
                onPressed: selectedOption == null
                    ? null
                    : () async {
                  try {
                    await FirebaseAnalytics.instance.logEvent(
                      name: 'personal_select',
                      parameters: {
                        'test_name': title,
                        'select': selectedOption ?? 0,
                      },
                    );

                    await Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (context) => DetailPage(
                          answer: widget.question['answer'][selectedOption]
                              .toString(),
                          question: widget.question['question'].toString(),
                        ),
                      ),
                    );
                  } catch (e) {
                    // ignore: avoid_print
                    print('Failed to log event: $e');
                  }
                },
                child: const Text(
                  '성격 보기',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
