import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:personalitytest/sub/question_page.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<StatefulWidget> createState() {
    return _MainPage();
  }
}

class _MainPage extends State<MainPage> {
  // 광고
  BannerAd? _bannerAd;
  bool _isBannerReady = false;

  String get _bannerAdUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-3940256099942544/6300978111'; // 테스트 배너
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/2934735716';
    }
    throw UnsupportedError('Unsupported platform');
  }

  Future<void> _signInAnonymously() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        final result = await FirebaseAuth.instance.signInAnonymously();
        print('✅ 익명 로그인 성공 UID: ${result.user?.uid}');
      } else {
        print('✅ 이미 로그인 되어있음 UID: ${user.uid}');
      }
    } catch (e) {
      print('❌ 익명 로그인 실패: $e');
    }
  }

  void _loadBanner() {
    _bannerAd = BannerAd(
      adUnitId: _bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          setState(() => _isBannerReady = true);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          setState(() => _isBannerReady = false);
        },
      ),
    )..load();
  }


  FirebaseDatabase database = FirebaseDatabase.instance;

  late DatabaseReference _testRef;
  List<String> testList = [];

  final FirebaseRemoteConfig remoteConfig = FirebaseRemoteConfig.instance;
  final Connectivity _connectivity = Connectivity();
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  bool _isDialogOpen = false; // 대화 상자 표시여부

  String welcomeTitle = '잼나는 심리 테스트';
  bool bannerUse = false;
  int itemHeight = 50;

  @override
  void initState() {
    super.initState();
    _testRef = database.ref('test');
    remoteConfigInit();
    _checkInternetConnection(); //초기 연결 상태 확인하기
    _connectivitySubscription =
        _connectivity.onConnectivityChanged.listen(_updateConnectionStatus);

    _signInAnonymously();
    _loadBanner();
  }

  Future<void> _checkInternetConnection() async {
    var connectivityResult = await _connectivity.checkConnectivity();
    _handleConnectionStatus(connectivityResult);
  }

  void _updateConnectionStatus(List<ConnectivityResult> result) {
    _handleConnectionStatus(result);
  }

  void _handleConnectionStatus(List<ConnectivityResult> result) {
    for (var element in result) {
      if (element == ConnectivityResult.mobile ||
          element == ConnectivityResult.wifi) {
        if (_isDialogOpen) {
          Navigator.of(context).pop(); // 대화 상자 닫기
          _isDialogOpen = false;
        }
        // 온라인이면 원격 설정 다시 가져오기
        remoteConfigInit();
        return;
      } else {
        _showOfflineDialog(); // 인터넷에 연결되지 않으면 대화 상자 표시하기
      }
    }
  }

  void _showOfflineDialog() {
    if (!_isDialogOpen && mounted) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          _isDialogOpen = true;
          return AlertDialog(
            title: const Text('심리 테스트 앱'),
            content: const Text(
                '지금은 인터넷에 연결되지 않아 심리 테스트앱을 '
                    '사용할 수 없습니다. 나중에 다시 실행해 주세요.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _isDialogOpen = false;
                },
                child: const Text('확인'),
              ),
            ],
          );
        },
      ).then((_) => _isDialogOpen = false); // 대화 상자를 닫을 때 _isDialogOpen = false
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    _connectivitySubscription.cancel(); // StreamSubscription 해제하기
    super.dispose();
  }

  void remoteConfigInit() async {
    await remoteConfig.fetch();
    await remoteConfig.activate(); // activate()를 명시적으로 호출하기
    
    
    setState(() {
      welcomeTitle = remoteConfig.getString('welcome').isEmpty
          ? '잼나는 심리 테스트'
          : remoteConfig.getString('welcome');
      bannerUse = remoteConfig.getBool('banner');
      itemHeight = remoteConfig.getInt('item_height');
      if (itemHeight <= 0) itemHeight = 50; // 기본값
    });
  }

  // Firebase에서 테스트 목록 가져오기
  Future<List<String>> loadAsset() async {
    try {
      testList.clear(); // ★ 이전 데이터 지우기
      final snapshot = await _testRef.get();
      for (var element in snapshot.children) {
        testList.add(element.value as String);
      }
      return testList;
    } catch (e) {
      print('Failed to load data: $e');
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: bannerUse
        ? AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          title: Text(
              welcomeTitle,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
          ),
        )
      : null,
      body: FutureBuilder<List<String>>(
        future: loadAsset(),
        builder: (context, snapshot) {
          // 연결 상태에 따라 다른 위젯을 보여주기
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Error: ${snapshot.error}'),
            );
          }

          final data = snapshot.data ?? [];
          if (data.isEmpty) {
            return const Center(
              child: Text('No Data'),
            );
          }

          return Container(
            color: const Color(0xFFF5F5F5), // 전체 배경 약간 연한 회색
            child: Scrollbar(
              thumbVisibility: true,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                itemCount: data.length,
                itemBuilder: (context, index) {
                  Map<String, dynamic> item;
                  try {
                    item = jsonDecode(data[index]);
                  } catch (e) {
                    return ListTile(
                      title: Text('JSON 파싱 오류: $e'),
                      subtitle: Text(data[index]),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        await FirebaseAnalytics.instance.logEvent(
                          name: 'test_click',
                          parameters: {
                            'test_name': item['title'].toString(),
                          },
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => QuestionPage(question: item),
                          ),
                        );
                      },
                      child: SizedBox(
                        height: itemHeight.toDouble(),
                        child: Card(
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          color: const Color(0xFFC9EEFF),
                          child: Center(
                            child: Text(
                              item['title'].toString(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: (_isBannerReady && _bannerAd != null)
          ? SizedBox(
        height: _bannerAd!.size.height.toDouble(),
        child: AdWidget(ad: _bannerAd!),
      )
          : null,
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF4A90E2),
        foregroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.add),
        onPressed: () async {
          // 기존 test 데이터 싹 비우고 다시
        //   await _testRef.remove();
        //
        //   await _testRef.push().set("""{
        //     "title": "당신이 좋아하는 애완동물은?",
        //     "question": "당신이 무인도에 도착했는데, 마침 떠내려온 상자를 열었을 때 보이는 이것은?",
        //     "selects": [
        //       "생존 키트",
        //       "휴대폰",
        //       "텐트",
        //       "무인도에서 살아남기"
        //     ],
        //     "answer": [
        //       "당신은 현실주의! 동물은 안 키운다!!",
        //       "당신은 늘 함께 있는 걸 좋아하는 강아지",
        //       "당신은 같은 공간을 공유하는 고양이",
        //       "당신은 낭만을 좋아하는 앵무새"
        //     ]
        //   }""");
        //
        //   await _testRef.push().set("""{
        //     "title": "5초 MBTI I/E 편",
        //     "question": "친구와 함께 간 미술관 당신이라면?",
        //     "selects": [
        //       "말이 많아짐",
        //       "생각이 많아짐"
        //     ],
        //     "answer": [
        //       "당신의 성향은 E",
        //       "당신의 성향은 I"
        //     ]
        //   }""");
        //
        //   await _testRef.push().set("""{
        //     "title": "당신은 어떤 사랑을 하고 싶나요?",
        //     "question": "목욕을 할 때 가장 먼저 비누칠을 하는 곳은?",
        //     "selects": [
        //       "머리",
        //       "상체",
        //       "하체"
        //     ],
        //     "answer": [
        //       "당신은 자만추를 추천해요.",
        //       "당신은 소개팅에서 새로운 사람을 소개받는 걸 좋아합니다.",
        //       "당신은 길 가다가 우연히 지나친 그런 인연을 좋아합니다."
        //     ]
        //   }""");

        //   await _testRef.push().set("""{
        //     "title": "당신의 숨겨진 성격 유형은?",
        //     "question": "하루를 시작할 때 가장 먼저 하는 행동은?",
        //     "selects": [
        //       "일정 확인하기",
        //       "문자/카톡 확인하기",
        //       "천천히 준비하며 여유 즐기기",
        //       "그냥 즉흥적으로 움직이기"
        //     ],
        //     "answer": [
        //       "계획형! 목적이 뚜렷한 성향입니다.",
        //       "관계형! 사람과 연결되는 걸 중요하게 생각해요.",
        //       "안정형! 편안한 분위기와 루틴을 좋아합니다.",
        //       "즉흥형! 새로운 자극과 변화를 즐깁니다."
        //     ]
        //   }""");
        //
        //   await _testRef.push().set("""{
        //     "title": "당신의 고민 해결 스타일은?",
        //     "question": "문제가 생겼을 때 당신은 가장 먼저 무엇을 하나요?",
        //     "selects": [
        //       "일단 검색부터 한다",
        //       "친구에게 물어본다",
        //       "가만히 상황을 분석한다",
        //       "일단 해보고 본다"
        //     ],
        //     "answer": [
        //       "정보 수집형! 논리적으로 해결하는 타입입니다.",
        //       "의논형! 사람과 함께 해결하는 걸 선호해요.",
        //       "분석형! 감정보다 사고를 우선합니다.",
        //       "행동형! 실천을 통해 답을 찾는 스타일입니다."
        //     ]
        //   }""");
        //
        //   await _testRef.push().set("""{
        //     "title": "당신의 연애 스타일은?",
        //     "question": "연인에게 듣고 싶은 말은?",
        //     "selects": [
        //       "오늘 하루 어땠어?",
        //       "너랑 있으니까 행복해",
        //       "필요한 거 있으면 말해",
        //       "너만 보고 있어"
        //     ],
        //     "answer": [
        //       "배려형! 대화를 통해 마음을 나누는 걸 좋아해요.",
        //       "감성형! 감정 표현이 풍부한 사랑을 추구합니다.",
        //       "실용형! 구체적 도움과 안정감을 중시합니다.",
        //       "직진형! 확실하고 강한 애정을 표현합니다."
        //     ]
        //   }""");
        //
        //   await _testRef.push().set("""{
        //     "title": "당신의 공부 스타일은?",
        //     "question": "공부하려고 책상에 앉았을 때 당신은?",
        //     "selects": [
        //       "계획표부터 작성한다",
        //       "필요한 자료를 정리한다",
        //       "일단 문제부터 풀어본다",
        //       "시험 전날 몰아서 한다"
        //     ],
        //     "answer": [
        //       "계획형 학습자! 준비를 탄탄하게 해요.",
        //       "정리형 학습자! 구조화된 정보를 선호합니다.",
        //       "실전형 학습자! 바로 적용하면서 배우는 스타일입니다.",
        //       "단기 집중형 학습자! 압박 속에서 강해요."
        //     ]
        //   }""");
        //
        //   await _testRef.push().set("""{
        //     "title": "당신의 스트레스 해소법은?",
        //     "question": "스트레스 받을 때 가장 당기게 되는 것은?",
        //     "selects": [
        //       "단 음식",
        //       "혼자만의 시간",
        //       "친구와 수다",
        //       "쇼핑이나 지름"
        //     ],
        //     "answer": [
        //       "감성 힐링형! 마음을 달래는 걸 선호합니다.",
        //       "혼자 충전형! 고요한 시간이 필수예요.",
        //       "소통 해소형! 사람과 함께 풀어요.",
        //       "변화 자극형! 새로운 자극으로 스트레스를 날립니다."
        //     ]
        //   }""");
        //   // 데이터 바뀌었으니 FutureBuilder 다시 돌리기
        //   setState(() {});
        },
      ),
    );
  }

  Future<String> loadAssets() async {
    return await rootBundle.loadString('res/api/list.json');
  }
}
