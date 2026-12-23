import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart' hide NotificationVisibility;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:disable_battery_optimization/disable_battery_optimization.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show WebSocket, File;
import 'dart:typed_data';

import '../../api/course.dart';
import '../../api/image.dart';
import '../../api/api_service.dart';
import '../../ai/ai_client.dart';
import '../../ai/answer_solver.dart';
import '../../models/presentation.dart';
import '../../session/account.dart';
import '../../platform.dart';
import '../../push/notification.dart';
import '../../utils/logger.dart';
import '../../utils/pptx_exporter.dart';
import '../../utils/storage.dart';
import '../../utils/time.dart';
import '../widget/image_thumbnail.dart';

part 'connect.dart';
part 'timeline.dart';
part 'ppt_view.dart';

class PresentationPage extends StatefulWidget {
  final String lessonId;
  final String title;

  const PresentationPage({
    super.key,
    required this.lessonId,
    required this.title,
  });

  @override
  State<PresentationPage> createState() => _PresentationPageState();
}

abstract class _PresentationPageStateBase extends State<PresentationPage> {
  WebSocket? _ws;
  final ScrollController _scrollController = ScrollController();
  final PageController _pageController = PageController();

  int _currentSlideIndex = 0; // 当前浏览的页码
  int _currentLessonSlideIndex = 0; // 课堂播放的页码
  int _totalCount = 0;
  List<Map<String, dynamic>> _slides = [];
  String? _currentPresentationId;
  String? _currentPresentationTitle;
  final List<String> _unlockedProblemIds = [];

  // AI 自动答题
  final Set<String> _aiAnsweredProblemIds = {};
  Timer? _autoAnswerTimer;

  bool _isLoading = false;
  bool _isInitialized = false;
  final List<TimelineEvent> _timeline = [];

  Problem? _currentProblem;
  String? _timelineProblemId; // 从timeline点击的题目
  final Map<String, String> _textAnswersByProblem = {};
  bool _isProblemExpanded = true;

  String? get _currentProblemId => _currentProblem?.problemId;

  List<String>? get _answer {
    final answers = _currentProblem?.answers;
    if (answers == null || answers.isEmpty) return null;
    return List<String>.from(answers);
  }

  set _answer(List<String>? value) {
    final problem = _currentProblem;
    if (problem == null) return;
    problem.answers
      ..clear()
      ..addAll(value ?? <String>[]);
  }

  String? get _textAnswer =>
      _currentProblemId == null ? null : _textAnswersByProblem[_currentProblemId];
  set _textAnswer(String? value) {
    final id = _currentProblemId;
    if (id == null) return;
    value == null ? _textAnswersByProblem.remove(id) : _textAnswersByProblem[id] = value;
  }

  // 图片选择相关
  final List<XFile> _selectedImages = [];
  static const int _maxImageCount = 9;
  final List<String> _uploadedImageUrls = []; // 已上传的图片 URL

  // 倒计时相关
  int? _countdownSeconds;
  Timer? _countdownTimer;

  // 全屏状态
  bool _isFullScreen = false;

  // 控件可见性
  bool _isControlsVisible = true;

  // 下载进度
  bool _isDownloading = false;
  int _downloadedCount = 0;
  int _downloadTotal = 0;

  void _toSlide(int slideIndex, {bool animate = true}) {
    final targetIndex = slideIndex - 1;
    if (targetIndex < 0) return;

    setState(() {
      _currentLessonSlideIndex = targetIndex;
      _currentSlideIndex = targetIndex;
      if (targetIndex < _slides.length) {
        _currentProblem = _slides[targetIndex]['problem'];
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;

      if (animate) {
        _pageController.animateToPage(
          targetIndex,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut
        );
      } else {
        _pageController.jumpToPage(targetIndex);
      }
    });
  }

  Future<void> _loadPresentation(String presentationId) async {
    if (_isLoading || presentationId == _currentPresentationId) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final pptData = await RCCourseApi().getPresentation(presentationId);
      if (pptData != null) {
        final presentation = Presentation.fromJson(pptData);
        setState(() {
          _slides = presentation.slides
              .map((slide) => {
                    'index': slide.index,
                    'cover': slide.cover,
                    'coverAlt': slide.coverAlt,
                    'thumbnail': slide.thumbnail,
                    'problem': slide.problem,
                  })
              .toList();
          _totalCount = presentation.slides.length;
          _currentPresentationId = presentationId;
          _currentPresentationTitle = presentation.title;
          if (_slides.isNotEmpty && _currentSlideIndex >= 0 && _currentSlideIndex < _slides.length) {
            _currentProblem = presentation.slides[_currentSlideIndex].problem;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      logger.e('加载 PPT 失败：$e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _startCountdown(int seconds) {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        if (_countdownSeconds != null && _countdownSeconds! > 0) {
          _countdownSeconds = _countdownSeconds! - 1;
        } else {
          timer.cancel();
        }
      });
    });
  }

  void _addTimelineEvents(List timeline) {
    for (var event in timeline) {
      final type = event['type'];
      final code = event['code'];
      final title = event['title'];
      final dt = event['dt'];
      final si = event['si'];
      final total = event['total'];
      final limit = event['limit'];
      final prob = event['prob'];
      final pres = event['pres'];

      if (type != null) {
        String eventType = type;
        String eventTitle = title ?? '';

        if (type == 'event' && code != null) {
          if (code == 'RANDOM_PICK') {
            eventType = 'randompick';
            eventTitle = title ?? '随机点名';
          }
        }

        if (eventType == 'slide') {
          continue;
        }

        setState(() {
          _timeline.add(TimelineEvent(
            type: eventType,
            code: code,
            title: eventTitle,
            slideIndex: si,
            total: total,
            limit: limit,
            timestamp: DateTime.fromMillisecondsSinceEpoch(dt),
            problemId: prob,
            presentationId: pres,
            problemDt: dt
          ));

          if (eventType == 'problem' && prob != null && !_unlockedProblemIds.contains(prob)) {
            _unlockedProblemIds.add(prob);
          }
        });
      }
    }

    _scrollTimelineToBottom();
  }

  /// 时间线滚动到底部
  void _scrollTimelineToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _getProblemTypeLabel(int type) {
    return ProblemType.fromId(type).label;
  }

  Future<void> _triggerAutoAnswer({String? problemId});

  Problem? _findProblemById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final slide in _slides) {
      final problem = slide['problem'];
      if (problem is Problem && problem.problemId == id) return problem;
    }
    return null;
  }

  /// 根据剩余时间计算何时开始答题（卡点提交）
  void _startAutoAnswerTimer(int totalSeconds, {String? problemId}) {
    _autoAnswerTimer?.cancel();

    if (!AiConfig.enabled || !AiConfig.isConfigured) return;

    final delaySeconds = AiConfig.delaySeconds;
    int waitSeconds;
    if (delaySeconds <= 0) {
      waitSeconds = 0;
    } else {
      var targetRemain = delaySeconds;
      // 设置超过总时长时，至少保留 5 秒答题
      if (targetRemain >= totalSeconds) {
        targetRemain = totalSeconds > 5 ? 5 : totalSeconds;
      }
      waitSeconds = totalSeconds - targetRemain;
      if (waitSeconds < 0) waitSeconds = 0;
    }

    if (waitSeconds == 0) {
      _triggerAutoAnswer(problemId: problemId);
    } else {
      logger.d('AI 进入延时答题，将在 $waitSeconds 秒后开始，problemId=$problemId');
      _autoAnswerTimer = Timer(Duration(seconds: waitSeconds), () {
        _triggerAutoAnswer(problemId: problemId);
      });
    }
  }
}

class _PresentationPageState extends _PresentationPageStateBase
    with _ConnectMixin, _TimelineMixin, _PptViewMixin {
  @override
  void initState() {
    super.initState();
    _initialize();
    _startForegroundService();
  }

  @override
  void dispose() {
    // 发送离开课堂消息
    if (_ws != null) {
      final leaveData = {
        "op": "leavelesson",
        "lessonid": widget.lessonId
      };
      _ws?.add(jsonEncode(leaveData));
    }

    _countdownTimer?.cancel();
    _autoAnswerTimer?.cancel();
    _ws?.close();
    _pageController.dispose();
    _scrollController.dispose();
    _stopForegroundService();

    // 恢复方向与系统栏
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    super.dispose();
  }

  Future<void> _initialize() async {
    await _checkToken();
    _connectWebSocket();
  }

  Future<void> _checkToken() async {
    final lessonToken = RCCourseApi().lessonToken;
    if (lessonToken == null) {
      final allAccounts = AccountManager.allAccounts;

      final results = await ApiService.sendForEachUser(
        allAccounts,
        (user) async {
          final api = RCCourseApi(user);
          return await api.checkIn(widget.lessonId);
        },
      );

      for (int i = 0; i < results.length; i++) {
        final result = results[i];
        final user = allAccounts[i];

        if (result != 0) {
          if (result == 50070){
            // 该课堂已开启动态二维码签到，请扫码签到进班
            if (mounted) {
              showDialog(
                context: context,
                builder: (BuildContext context) {
                  return AlertDialog(
                    content: const Text('请先扫描动态二维码'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('确定')
                      ),
                    ]
                  );
                },
              );
            }
            return;
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Uid${user.uid}签到错误：$result'))
              );
            }
          }
        }
      }
    }
  }

  @override
  Future<void> _triggerAutoAnswer({String? problemId}) async {
    final targetId = problemId ?? _currentProblem?.problemId;
    if (targetId == null || targetId.isEmpty) return;
    if (!AiConfig.enabled || !AiConfig.isConfigured) return;
    if (_aiAnsweredProblemIds.contains(targetId)) return;

    final target = (_currentProblem?.problemId == targetId)
        ? _currentProblem
        : _findProblemById(targetId);
    if (target == null) {
      logger.e('AI 答题：未找到题目 problemId=$targetId');
      return;
    }

    _aiAnsweredProblemIds.add(targetId);

    if (mounted) {
      setState(() {
        _currentProblem = target;
        _answer = null;
        _textAnswer = null;
        _selectedImages.clear();
        _uploadedImageUrls.clear();
      });
    }

    // 文字为空或强制附带图片时，把题目所在 PPT 页的图片一并发送给模型
    final forceImage = AiConfig.forceImage;
    final isTextEmpty = target.body.trim().isEmpty ||
        (target.options != null &&
            target.options!.every((o) => o.value.trim().isEmpty));
    var slideIndex = _slides.indexWhere((slide) {
      final problem = slide['problem'];
      return problem is Problem && problem.problemId == target.problemId;
    });
    if (slideIndex < 0) slideIndex = _currentSlideIndex;

    String? imageUrl;
    if ((forceImage || isTextEmpty) &&
        slideIndex >= 0 &&
        slideIndex < _slides.length) {
      imageUrl = _slides[slideIndex]['coverAlt'] as String?;
    }

    logger.d('AI 开始答题，problemId=$targetId，类型=${target.problemType}');
    AiAnswer? answer;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        answer = await AnswerSolver.solveProblem(target, imageUrl: imageUrl);
        if (answer.choices.isNotEmpty ||
            answer.blanks.isNotEmpty ||
            answer.text.isNotEmpty) {
          break;
        }
      } catch (e) {
        logger.e('AI 答题失败（第${attempt + 1}次）：$e');
      }
      if (attempt == 0) {
        await Future.delayed(const Duration(seconds: 2));
      }
    }

    if (answer == null ||
        (answer.choices.isEmpty &&
            answer.blanks.isEmpty &&
            answer.text.isEmpty)) {
      _aiAnsweredProblemIds.remove(targetId);
      logger.e('AI 未返回有效答案，取消提交 problemId=$targetId');
      return;
    }

    if (!mounted) return;
    if (_currentProblem?.problemId != target.problemId) {
      logger.e('AI 答题期间题目已切换，取消提交 problemId=$targetId');
      return;
    }

    final values = _resolveAiAnswer(target, answer);
    if (values == null || values.isEmpty) {
      _aiAnsweredProblemIds.remove(targetId);
      logger.e(
        'AI 答案无法匹配题目，取消提交 problemId=$targetId choices=${answer.choices}',
      );
      return;
    }

    logger.d('AI 返回答案 problemId=$targetId：$values');
    setState(() {
      if (target.problemType == 5) {
        _textAnswer = values.first;
      } else {
        _answer = values;
      }
    });

    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || _currentProblem?.problemId != target.problemId) return;
    await _submitAnswer();
  }

  List<String>? _resolveAiAnswer(Problem target, AiAnswer answer) {
    switch (target.problemType) {
      case 1:
      case 3:
        final keys = AnswerSolver.matchProblemOptions(answer, target.options);
        if (keys.isNotEmpty) return [keys.first];
        final fallback = _fallbackChoiceKeys(target, answer.choices);
        return fallback == null ? null : [fallback.first];
      case 2:
        final keys = AnswerSolver.matchProblemOptions(answer, target.options);
        if (keys.isNotEmpty) return keys.toSet().toList()..sort();
        return _fallbackChoiceKeys(target, answer.choices);
      case 4:
        final blanks = answer.blanks
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (blanks.isNotEmpty) return blanks;
        return answer.text.isEmpty ? null : [answer.text];
      case 5:
        if (answer.text.isNotEmpty) return [answer.text];
        if (answer.choices.isNotEmpty) return [answer.choices.first];
        if (answer.blanks.isNotEmpty) return [answer.blanks.join('\n')];
        return null;
      default:
        return null;
    }
  }

  /// 模型直接返回合法选项 key（如 "A" 或 "AC"）时的兜底匹配
  List<String>? _fallbackChoiceKeys(Problem target, List<String> candidates) {
    final options = target.options;
    if (options == null || options.isEmpty) return null;
    final validKeys = options.map((o) => o.key.toUpperCase()).toSet();
    final result = <String>[];
    for (final raw in candidates) {
      final cleaned = raw.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
      if (cleaned.isEmpty) continue;
      if (validKeys.contains(cleaned)) {
        if (!result.contains(cleaned)) result.add(cleaned);
      } else if (cleaned.length > 1 &&
          cleaned.split('').every(validKeys.contains)) {
        for (final key in cleaned.split('')) {
          if (!result.contains(key)) result.add(key);
        }
      }
    }
    if (result.isEmpty) return null;
    result.sort();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isFullScreen,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _isFullScreen) {
          _toggleFullScreen();
        }
      },
      child: Scaffold(
        appBar: _isFullScreen ? null : AppBar(
        title: Text(widget.title),
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    '加载 PPT 中...',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          : !_isInitialized
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text(
                        '等待课堂数据...',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : _isFullScreen
                  ? ColoredBox(
                      color: Colors.black,
                      child: _buildFullScreenPPT(),
                    )
                  : Column(
                  children: [
                    _buildSlideViewer(),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            if (_currentProblem != null)
                              _buildProblemPanel(),
                            _buildTimelineList(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
      ),
    );
  }
}
