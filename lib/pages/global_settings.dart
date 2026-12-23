import 'package:flutter/material.dart';

import '../ai/ai_client.dart';
import '../ui/glass.dart';

class GlobalSettingsPage extends StatefulWidget {
  const GlobalSettingsPage({super.key});

  @override
  State<GlobalSettingsPage> createState() => _GlobalSettingsPageState();
}

class _GlobalSettingsPageState extends State<GlobalSettingsPage> {
  final _urlController = TextEditingController(text: AiConfig.url);
  final _keyController = TextEditingController(text: AiConfig.apiKey);
  final _modelController = TextEditingController(text: AiConfig.model);
  final _delayMinController = TextEditingController();
  final _delaySecController = TextEditingController();

  bool _enableAiAnswer = false;
  bool _forceAiImage = false;
  bool _isTesting = false;

  @override
  void initState() {
    super.initState();
    _enableAiAnswer = AiConfig.enabled;
    _forceAiImage = AiConfig.forceImage;
    final delaySeconds = AiConfig.delaySeconds;
    _delayMinController.text = (delaySeconds ~/ 60).toString();
    _delaySecController.text = (delaySeconds % 60).toString();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _keyController.dispose();
    _modelController.dispose();
    _delayMinController.dispose();
    _delaySecController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await AiConfig.save(
      url: _urlController.text,
      apiKey: _keyController.text,
      model: _modelController.text,
    );
    final min = int.tryParse(_delayMinController.text) ?? 0;
    final sec = int.tryParse(_delaySecController.text) ?? 0;
    await AiConfig.setDelaySeconds(min * 60 + sec);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('AI 设置已保存')),
    );
  }

  Future<void> _test() async {
    setState(() => _isTesting = true);
    try {
      final reply = await AiClient.chat(
        [
          {'role': 'user', 'content': '请只回复：连接成功'},
        ],
        url: _urlController.text,
        apiKey: _keyController.text,
        model: _modelController.text,
      );
      _showMessage('连接成功：${reply.trim()}');
    } catch (e) {
      _showMessage('连接失败：$e');
    } finally {
      if (mounted) {
        setState(() => _isTesting = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
          color: GlassColors.muted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('全局设置'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          _sectionLabel('AI 自动答题'),
          GlassPanel(
            radius: 26,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      gradient: GlassColors.gradient,
                      boxShadow: [
                        BoxShadow(
                          color: GlassColors.accent.withValues(alpha: 0.3),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.auto_awesome, size: 18, color: Colors.white),
                  ),
                  title: const Text(
                    '开启自动答题',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    '雨课堂发布题目后自动调用大模型作答并提交',
                    style: TextStyle(fontSize: 12, color: GlassColors.muted),
                  ),
                  value: _enableAiAnswer,
                  onChanged: (value) async {
                    setState(() => _enableAiAnswer = value);
                    await AiConfig.setEnabled(value);
                  },
                ),
                Divider(height: 1, color: GlassColors.ink.withValues(alpha: 0.07)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF14B8A6), Color(0xFF22D3EE)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF14B8A6).withValues(alpha: 0.28),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.image_outlined, size: 18, color: Colors.white),
                  ),
                  title: const Text(
                    '强制发送 PPT 图片给 AI',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    '选项是图片时必须开启（需配置支持视觉的模型）',
                    style: TextStyle(fontSize: 12, color: GlassColors.muted),
                  ),
                  value: _forceAiImage,
                  onChanged: (value) async {
                    setState(() => _forceAiImage = value);
                    await AiConfig.setForceImage(value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'API 地址',
                hintText: AiConfig.defaultUrl,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
          const SizedBox(height: 10),
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextField(
              controller: _keyController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'API Key',
                hintText: 'sk-...',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
          const SizedBox(height: 10),
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextField(
              controller: _modelController,
              decoration: const InputDecoration(
                labelText: '模型名称',
                hintText: 'gpt-4o / qwen-vl-max / glm-4v',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
          _sectionLabel('延时答题 · 卡点提交'),
          GlassPanel(
            radius: 24,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _delayMinController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '分',
                          suffixText: '分钟',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _delaySecController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '秒',
                          suffixText: '秒',
                        ),
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 10, 4, 2),
                  child: Text(
                    '这里填的是倒计时还剩多少时间开始答。例如总限时 120 秒，填 1 分 0 秒，则剩 60 秒时 AI 开始答题并提交；填 0 秒表示收到题立刻答。',
                    style: TextStyle(fontSize: 12, color: GlassColors.muted, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: GlassSecondaryButton(
                  icon: Icons.wifi_tethering_rounded,
                  label: _isTesting ? '测试中...' : '测试连接',
                  onPressed: _isTesting ? null : _test,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlassPrimaryButton(
                  icon: Icons.save_rounded,
                  label: '保存设置',
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
