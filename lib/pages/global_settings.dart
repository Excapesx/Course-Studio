import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ai/ai_client.dart';
import '../ui/glass.dart';
import '../ui/glass_toast.dart';

class GlobalSettingsPage extends StatefulWidget {
  const GlobalSettingsPage({super.key});

  @override
  State<GlobalSettingsPage> createState() => _GlobalSettingsPageState();
}

class _GlobalSettingsPageState extends State<GlobalSettingsPage> {
  final _urlController = TextEditingController(text: AiConfig.url);
  final _keyController = TextEditingController(text: AiConfig.apiKey);
  final _modelController = TextEditingController(text: AiConfig.model);

  bool _enableAiAnswer = false;
  bool _forceAiImage = false;
  bool _isTesting = false;
  bool _obscureKey = true;
  int _delayMin = 0;
  int _delaySec = 0;

  String? _testStatus;
  bool? _testOk;
  int? _selectedProvider;

  static const List<(String, String, String)> _providers = [
    ('OpenAI', 'https://api.openai.com/v1/chat/completions', 'gpt-4o-mini'),
    ('DeepSeek', 'https://api.deepseek.com/v1/chat/completions', 'deepseek-chat'),
    ('通义千问', 'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions', 'qwen-plus'),
    ('智谱', 'https://open.bigmodel.cn/api/paas/v4/chat/completions', 'glm-4-flash'),
  ];

  static const List<(int, String)> _delayPresets = [
    (0, '立刻作答'),
    (30, '30 秒'),
    (60, '1 分钟'),
  ];

  @override
  void initState() {
    super.initState();
    _enableAiAnswer = AiConfig.enabled;
    _forceAiImage = AiConfig.forceImage;
    final delaySeconds = AiConfig.delaySeconds;
    _delayMin = delaySeconds ~/ 60;
    _delaySec = delaySeconds % 60;
    final currentUrl = _urlController.text.trim();
    for (var i = 0; i < _providers.length; i++) {
      if (_providers[i].$2 == currentUrl) {
        _selectedProvider = i;
        break;
      }
    }
  }

  void _applyProvider(int? index) {
    setState(() {
      _selectedProvider = index;
      if (index != null) {
        final provider = _providers[index];
        _urlController.text = provider.$2;
        _modelController.text = provider.$3;
      }
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _keyController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await AiConfig.save(
      url: _urlController.text,
      apiKey: _keyController.text,
      model: _modelController.text,
    );
    await AiConfig.setDelaySeconds(_delayMin * 60 + _delaySec);
    if (!mounted) return;
    setState(() {});
    _showMessage('AI 设置已保存');
  }

  Future<void> _test() async {
    setState(() {
      _isTesting = true;
      _testStatus = null;
      _testOk = null;
    });
    try {
      final reply = await AiClient.chat(
        [
          {'role': 'user', 'content': '请只回复：连接成功'},
        ],
        url: _urlController.text,
        apiKey: _keyController.text,
        model: _modelController.text,
      );
      if (!mounted) return;
      setState(() {
        _testOk = true;
        _testStatus = '连接成功 · ${reply.trim()}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testOk = false;
        _testStatus = '连接失败 · $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isTesting = false);
      }
    }
  }

  Future<void> _pickModel() async {
    FocusScope.of(context).unfocus();
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x33101426),
      builder: (sheetContext) => _ModelPickerSheet(
        url: _urlController.text,
        apiKey: _keyController.text,
      ),
    );
    if (selected != null && selected.isNotEmpty) {
      setState(() {
        _modelController.text = selected;
      });
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    GlassToast.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('全局设置'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        physics: const BouncingScrollPhysics(),
        children: [
          const _SectionLabel('AI 自动答题'),
          GlassPanel(
            radius: 26,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Column(
              children: [
                _SwitchTile(
                  gradient: GlassColors.gradient,
                  icon: Icons.auto_awesome_rounded,
                  title: '开启自动答题',
                  subtitle: '雨课堂发布题目后自动调用大模型作答并提交',
                  value: _enableAiAnswer,
                  onChanged: (value) async {
                    setState(() => _enableAiAnswer = value);
                    await AiConfig.setEnabled(value);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Divider(height: 1, color: GlassColors.ink.withValues(alpha: 0.06)),
                ),
                _SwitchTile(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF14B8A6), Color(0xFF22D3EE)],
                  ),
                  icon: Icons.image_outlined,
                  title: '强制发送 PPT 图片给 AI',
                  subtitle: '选项是图片时必须开启（需支持视觉的模型）',
                  value: _forceAiImage,
                  onChanged: (value) async {
                    setState(() => _forceAiImage = value);
                    await AiConfig.setForceImage(value);
                  },
                ),
              ],
            ),
          ),
          const _SectionLabel('模型服务'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _providers.length; i++)
                  _ProviderChip(
                    label: _providers[i].$1,
                    selected: _selectedProvider == i,
                    onTap: () => _applyProvider(i),
                  ),
                _ProviderChip(
                  label: '自定义',
                  selected: _selectedProvider == null,
                  onTap: () => _applyProvider(null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: _GlassField(
              label: 'API 地址',
              controller: _urlController,
              hint: AiConfig.defaultUrl,
              keyboardType: TextInputType.url,
              onChanged: (_) {
                if (_selectedProvider != null) {
                  setState(() => _selectedProvider = null);
                }
              },
            ),
          ),
          const SizedBox(height: 10),
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(16, 10, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: _GlassField(
                    label: 'API Key',
                    controller: _keyController,
                    hint: 'sk-...',
                    obscureText: _obscureKey,
                  ),
                ),
                IconButton(
                  tooltip: _obscureKey ? '显示密钥' : '隐藏密钥',
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  icon: Icon(
                    _obscureKey ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    size: 20,
                    color: GlassColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _GlassField(
                    label: '模型名称',
                    controller: _modelController,
                    hint: 'gpt-4o / qwen-vl-max / glm-4v',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _MiniActionButton(
                    icon: Icons.refresh_rounded,
                    label: '获取模型',
                    onTap: _pickModel,
                  ),
                ),
              ],
            ),
          ),
          const _SectionLabel('延时答题 · 卡点提交'),
          Row(
            children: [
              Expanded(
                child: _GlassStepper(
                  label: '分钟',
                  value: _delayMin,
                  min: 0,
                  max: 60,
                  onChanged: (v) => setState(() => _delayMin = v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _GlassStepper(
                  label: '秒',
                  value: _delaySec,
                  min: 0,
                  max: 59,
                  onChanged: (v) => setState(() => _delaySec = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final preset in _delayPresets) ...[
                _PresetChip(
                  label: preset.$2,
                  selected: (_delayMin * 60 + _delaySec) == preset.$1,
                  onTap: () {
                    setState(() {
                      _delayMin = preset.$1 ~/ 60;
                      _delaySec = preset.$1 % 60;
                    });
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: Text(
              '填写倒计时还剩多少时间开始作答。例如总限时 120 秒，设为 1 分 0 秒，则剩余 60 秒时 AI 开始答题并提交；0 分 0 秒表示收到题立刻作答。',
              style: TextStyle(fontSize: 12, color: GlassColors.muted, height: 1.55),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: GlassSecondaryButton(
                  height: 54,
                  icon: Icons.wifi_tethering_rounded,
                  label: _isTesting ? '测试中...' : '测试连接',
                  onPressed: _isTesting ? null : _test,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlassPrimaryButton(
                  height: 54,
                  icon: Icons.save_rounded,
                  label: '保存设置',
                  onPressed: _save,
                ),
              ),
            ],
          ),
          if (_testStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 14, left: 6, right: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _testOk == true ? Icons.check_circle_rounded : Icons.error_rounded,
                    size: 16,
                    color: _testOk == true ? const Color(0xFF12B76A) : const Color(0xFFEF4444),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _testStatus!,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                        color: _testOk == true ? const Color(0xFF0E9F6E) : const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 10),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 11,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: GlassColors.gradient,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: GlassColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final LinearGradient gradient;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchTile({
    required this.gradient,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: gradient,
          boxShadow: [
            BoxShadow(
              color: gradient.colors.first.withValues(alpha: 0.28),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, size: 19, color: Colors.white),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.3),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: GlassColors.muted, height: 1.4),
        ),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _GlassField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  const _GlassField({
    required this.label,
    required this.controller,
    this.hint,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: GlassColors.muted,
          ),
        ),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: GlassColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13.5, color: GlassColors.faint, fontWeight: FontWeight.w500),
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ],
    );
  }
}

class _ProviderChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ProviderChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: selected
                ? [Colors.white.withValues(alpha: 0.7), Colors.white.withValues(alpha: 0.34)]
                : [Colors.white.withValues(alpha: 0.34), Colors.white.withValues(alpha: 0.14)],
          ),
          border: Border.all(
            color: selected
                ? GlassColors.accent.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.75),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF3C48A0).withValues(alpha: selected ? 0.18 : 0.08),
              blurRadius: 12,
              offset: const Offset(0, 5),
              spreadRadius: -4,
            ),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? GlassColors.accent : GlassColors.muted,
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected
              ? Colors.white.withValues(alpha: 0.62)
              : Colors.white.withValues(alpha: 0.26),
          border: Border.all(
            color: selected
                ? GlassColors.accent.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.7),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: selected ? GlassColors.accent : GlassColors.muted,
          ),
        ),
      ),
    );
  }
}

class _MiniActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MiniActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: GlassColors.accent.withValues(alpha: 0.12),
          border: Border.all(color: GlassColors.accent.withValues(alpha: 0.18), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: GlassColors.accent),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: GlassColors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 玻璃时间步进器：− 数值 +
class _GlassStepper extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _GlassStepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: GlassColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _StepButton(
                icon: Icons.remove_rounded,
                enabled: value > min,
                onTap: () {
                  if (value > min) {
                    HapticFeedback.selectionClick();
                    onChanged(value - 1);
                  }
                },
              ),
              Expanded(
                child: Center(
                  child: Text(
                    value.toString().padLeft(2, '0'),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: GlassColors.ink,
                      letterSpacing: 0.5,
                      height: 1,
                    ),
                  ),
                ),
              ),
              _StepButton(
                icon: Icons.add_rounded,
                enabled: value < max,
                onTap: () {
                  if (value < max) {
                    HapticFeedback.selectionClick();
                    onChanged(value + 1);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.35,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GlassColors.accent.withValues(alpha: 0.12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1),
          ),
          child: Icon(icon, size: 18, color: GlassColors.accent),
        ),
      ),
    );
  }
}

/// 自动获取模型列表并选择
class _ModelPickerSheet extends StatefulWidget {
  final String url;
  final String apiKey;

  const _ModelPickerSheet({required this.url, required this.apiKey});

  @override
  State<_ModelPickerSheet> createState() => _ModelPickerSheetState();
}

class _ModelPickerSheetState extends State<_ModelPickerSheet> {
  late Future<List<String>> _future;
  final _searchController = TextEditingController();
  String _keyword = '';

  @override
  void initState() {
    super.initState();
    _future = AiClient.listModels(url: widget.url, apiKey: widget.apiKey);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.68;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.97),
                  Colors.white.withValues(alpha: 0.91),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.95), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF3C48A0).withValues(alpha: 0.22),
                  blurRadius: 32,
                  offset: const Offset(0, -8),
                  spreadRadius: -6,
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: GlassColors.ink.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 14, 2, 10),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 18, color: GlassColors.accent),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '选择模型',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      color: GlassColors.muted,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: GlassColors.ink.withValues(alpha: 0.05),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _keyword = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    hintText: '搜索模型...',
                    prefixIcon: Icon(Icons.search_rounded, size: 18),
                    prefixIconConstraints: BoxConstraints(minWidth: 32, minHeight: 32),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: FutureBuilder<List<String>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 30, color: Color(0xFFEF4444)),
                            const SizedBox(height: 8),
                            Text(
                              '${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12.5, color: GlassColors.muted, height: 1.45),
                            ),
                            const SizedBox(height: 12),
                            GlassSecondaryButton(
                              height: 40,
                              label: '重试',
                              icon: Icons.refresh_rounded,
                              onPressed: () {
                                setState(() {
                                  _future = AiClient.listModels(url: widget.url, apiKey: widget.apiKey);
                                });
                              },
                            ),
                          ],
                        ),
                      );
                    }
                    final all = snapshot.data ?? const <String>[];
                    final models = _keyword.isEmpty
                        ? all
                        : all.where((m) => m.toLowerCase().contains(_keyword)).toList();
                    if (models.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 30),
                        child: Center(
                          child: Text(
                            '没有匹配的模型',
                            style: TextStyle(fontSize: 13, color: GlassColors.muted),
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(top: 2, bottom: 4),
                      physics: const BouncingScrollPhysics(),
                      itemCount: models.length,
                      itemBuilder: (context, index) {
                        final model = models[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Material(
                            color: Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(16),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => Navigator.of(context).pop(model),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    const Icon(Icons.smart_toy_outlined, size: 17, color: GlassColors.accent),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        model,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, size: 18, color: GlassColors.faint),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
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
