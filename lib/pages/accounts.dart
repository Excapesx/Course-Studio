import 'package:flutter/material.dart';
import 'dart:async';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../session/account.dart';
import '../models/user.dart';
import '../platform.dart';
import '../ui/glass.dart';
import '../ui/glass_toast.dart';
import '../utils/logger.dart';
import '../push/easemob.dart';
import '../push/update.dart';
import 'widget/avatar.dart';
import 'login.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> with TickerProviderStateMixin {
  List<User> _accounts = [];
  final Set<String> _selectedAccounts = <String>{};
  bool _isMultiSelectMode = false;
  String? _currentAccountId;
  PlatformType _selectedPlatform = PlatformManager().currentPlatform;
  StreamSubscription? _accountChangeSubscription;

  @override
  void initState() {
    super.initState();
    _loadAccounts();

    // 监听账户变更事件
    _accountChangeSubscription =
        AccountChangeNotifier().accountChanges.listen((_) {
          if (mounted) {
            _loadAccounts();
          }
        });

    // 监听环信连接状态变化
    EasemobIM().setConnectionCallback((connected) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _accountChangeSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadAccounts() async {
    setState(() {
      _accounts = AccountManager.allAccounts;
      _currentAccountId = AccountManager.currentSessionId;
    });

    final invalidCount = _accounts.where((u) => !u.status).length;
    if (invalidCount == 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      GlassToast.show(
        context,
        '有 $invalidCount 个账号已失效，请重新登录',
        error: true,
        duration: const Duration(seconds: 3),
      );
    });
  }

  void _toggleSelection(String userId) {
    setState(() {
      if (_selectedAccounts.contains(userId)) {
        _selectedAccounts.remove(userId);
      } else {
        _selectedAccounts.add(userId);
      }
      if (_selectedAccounts.isEmpty) _isMultiSelectMode = false;
    });
  }

  void _toggleMultiSelect() {
    setState(() {
      _isMultiSelectMode = !_isMultiSelectMode;
      if (!_isMultiSelectMode) _selectedAccounts.clear();
    });
  }

  Future<void> _deleteSelectedAccounts() async {
    if (_selectedAccounts.isNotEmpty) {
      await AccountManager.removeAccounts(_selectedAccounts.toList());
      await _loadAccounts();
      _toggleMultiSelect();
    }
  }

  Future<void> _switchToAccount(User user) async {
    if (user.uid == _currentAccountId) {
      return;
    }
    await AccountManager.setCurrentSession(user.uid);
  }

  void _onReorderStart(int index) {
    setState(() {
      _isMultiSelectMode = true;
      _selectedAccounts.add(_accounts[index].uid);
    });
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    // 当前账号固定在首位
    final currentIndex = _accounts.indexWhere((u) => u.uid == _currentAccountId);
    final minIndex = currentIndex == -1 ? 0 : currentIndex + 1;
    if (newIndex < minIndex) newIndex = minIndex;
    if (oldIndex == newIndex) return;
    AccountManager.moveAccount(oldIndex, newIndex);
    setState(() {});
  }

  Future<void> _navigateToPasswordLogin() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage(initialLoginType: 'password')),
    );
    if (result == true) {
      await _loadAccounts();
    }
  }

  Future<void> _navigateToCaptchaLogin() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage(initialLoginType: 'captcha')),
    );
    if (result == true) {
      await _loadAccounts();
    }
  }

  Future<void> _showQRCodeLoginDialog() async {
    final qrState = QRCodeLoginState();

    if (!await qrState.initialize()) {
      if (mounted) {
        GlassToast.show(context, '获取二维码失败', error: true);
      }
      qrState.dispose();
      return;
    }

    qrState.startPolling((bool success) async {
      if (success && await handleLoginSuccess(context) && mounted) {
        Navigator.pop(context, true);
        await _loadAccounts();
      }
      qrState.dispose();
    });

    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            qrState.onRefresh = () {
              setState(() {});
            };
            
            return PopScope(
              canPop: true,
              onPopInvokedWithResult: (bool didPop, Object? result) {
                if (didPop) {
                  qrState.isLoginActive = false;
                  qrState.dispose();
                }
              },
              child: AlertDialog(
                title: const Text('二维码登录'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withValues(alpha: 0.1),
                            spreadRadius: 2,
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: qrState.qrImageUrl != null
                          ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          qrState.qrImageUrl!,
                          fit: BoxFit.contain,
                        ),
                      )
                          : qrState.isLoading
                          ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 8),
                            Text('生成中...', style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      )
                          : const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline, size: 48, color: Colors.grey),
                            SizedBox(height: 8),
                            Text('二维码加载失败', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      PlatformManager().isChaoxing ?
                      '使用学习通APP扫码登录' : '使用微信扫码登录',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '二维码失效时会自动刷新',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    child: const Text('取消'),
                    onPressed: () {
                      qrState.isLoginActive = false;
                      qrState.dispose();
                      Navigator.pop(context);
                    }
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    qrState.dispose();
  }

  Widget _buildListItemContent(BuildContext context, User user, bool isSelected, bool isCurrentAccount) {
    return InkWell(
      onTap: _isMultiSelectMode ? null : () => _switchToAccount(user),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AvatarWidget(
                  key: ValueKey(user.avatar),
                  imageUrl: user.avatar,
                  size: 46,
                  borderRadius: 16,
                ),
                if (!user.status)
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.error_rounded, color: Color(0xFFEF4444), size: 13),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: GlassColors.ink,
                          ),
                        ),
                      ),
                      if (isCurrentAccount)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            gradient: GlassColors.gradient,
                            boxShadow: [
                              BoxShadow(
                                color: GlassColors.accent.withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Text(
                            '当前',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.1,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ID ${user.uid} · ${user.phone}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: GlassColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (isCurrentAccount && PlatformManager().isChaoxing)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  if (EasemobIM().isLoggedIn) {
                    await EasemobIM().logout();
                  } else {
                    await EasemobIM().loginCurrentAccount();
                  }
                  if (mounted) setState(() {});
                },
                child: Container(
                  width: 32,
                  height: 32,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.5),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
                  ),
                  child: Icon(
                    EasemobIM().isLoggedIn
                        ? Icons.notifications_rounded
                        : Icons.notifications_off_rounded,
                    size: 17,
                    color: EasemobIM().isLoggedIn ? GlassColors.accent : GlassColors.faint,
                  ),
                ),
              ),
            if (_isMultiSelectMode)
              Checkbox(
                value: isSelected,
                onChanged: (bool? value) {
                  if (value != null) _toggleSelection(user.uid);
                },
              )
            else
              const Padding(
                padding: EdgeInsets.only(left: 3, right: 1),
                child: Icon(Icons.chevron_right_rounded, color: GlassColors.faint, size: 21),
              ),
          ],
        ),
      ),
    );
  }

  void _showAboutDialog() async {
    final packageInfo = await PackageInfo.fromPlatform();

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final colorScheme = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          title: Row(
            children: [
              Image.asset(
                'images/logo.png',
                width: 40,
                height: 40,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Course Studio'),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '版本 ${packageInfo.version}',
                  style: TextStyle(color: colorScheme.outline),
                ),
                const SizedBox(height: 12),
                const Text('一个管理学习通、雨课堂课程的应用。'),
                const Text('支持多账号管理、AI 自动答题、一键导出 PPT、液态玻璃界面等功能。'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('开发者：'),
                    GestureDetector(
                      onTap: () async {
                        final Uri url =
                        Uri.parse('https://github.com/Excapesx');
                        if (await canLaunchUrl(url)) {
                          await launchUrl(
                            url,
                            mode: LaunchMode.inAppBrowserView
                          );
                        }
                      },
                      child: Text(
                        'Excapesx',
                        style: TextStyle(color: colorScheme.primary)
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actionsOverflowButtonSpacing: 8,
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(dialogContext).pop();
                        await Update.checkUpdate(ignoreSkip: true);
                      },
                      icon: const Icon(Icons.system_update_alt, size: 18),
                      label: const Text('检查更新'),
                    ),
                    const SizedBox(width: 4),
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.of(dialogContext).pop();
                        final success = await exportLog();
                        if (mounted && success != null) {
                          GlassToast.show(
                            context,
                            success ? '日志已分享' : '日志分享失败',
                            error: !success,
                          );
                        }
                      },
                      icon: const Icon(Icons.file_upload_outlined, size: 18),
                      label: const Text('导出日志'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('关闭')
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '账号',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: GlassColors.ink),
            ),
            const SizedBox(height: 2),
            Text(
              _accounts.isEmpty
                  ? '添加账号后即可开始使用'
                  : '共 ${_accounts.length} 个账号 · 点击卡片即可切换',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: GlassColors.muted),
            ),
          ],
        ),
        actions: [
          if (_isMultiSelectMode)
            IconButton(
              icon: const Icon(Icons.done),
              tooltip: '完成',
              onPressed: _toggleMultiSelect
            ),
          if (_isMultiSelectMode)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _deleteSelectedAccounts,
              tooltip: '删除选中账号',
            ),
          if (_selectedPlatform == PlatformType.rainClassroom)
            StatefulBuilder(
              builder: (context, setState) {
                // 服务器类型与颜色
                const serverColors = {
                  RainClassroomServerType.yuketang: Color(0xFF5096F5),
                  RainClassroomServerType.pro: Color(0xFF7B3BB5),
                  RainClassroomServerType.changjiang: Color(0xFFC21F30),
                  RainClassroomServerType.huanghe: Color(0xFFB57232)
                };
                
                final serverColor = serverColors[PlatformManager().currentServer];
                return PopupMenuButton<RainClassroomServerType>(
                  icon: Icon(Icons.dns, color: serverColor),
                  tooltip: '切换服务器',
                  onSelected: (RainClassroomServerType server) async {
                    await PlatformManager().setServer(server);
                  },
                  itemBuilder: (BuildContext context) => [
                PopupMenuItem<RainClassroomServerType>(
                  enabled: true,
                  child: StatefulBuilder(
                    builder: (BuildContext context, StateSetter setPopupState) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RadioGroup<RainClassroomServerType>(
                            groupValue: PlatformManager().currentServer,
                            onChanged: (RainClassroomServerType? value) async {
                              if (value != null) {
                                await PlatformManager().setServer(value);
                                Navigator.pop(context);
                                // 延迟执行以确保弹窗关闭后再刷新
                                Future.microtask(() => setState(() {}));
                              }
                            },
                            child: Column(
                              children: [
                                RadioListTile<RainClassroomServerType>(
                                  title: const Text('雨课堂'),
                                  value: RainClassroomServerType.yuketang,
                                  dense: true
                                ),
                                RadioListTile<RainClassroomServerType>(
                                  title: const Text('荷塘 · 雨课堂'),
                                  value: RainClassroomServerType.pro,
                                  dense: true
                                ),
                                RadioListTile<RainClassroomServerType>(
                                  title: const Text('长江 · 雨课堂'),
                                  value: RainClassroomServerType.changjiang,
                                  dense: true
                                ),
                                RadioListTile<RainClassroomServerType>(
                                  title: const Text('黄河 · 雨课堂'),
                                  value: RainClassroomServerType.huanghe,
                                  dense: true
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
                );
              },
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz),
            onSelected: (String result) {
              if (result == 'about') {
                _showAboutDialog();
              }
            },
            itemBuilder: (BuildContext context) => [
              // 平台切换菜单项
              PopupMenuItem<String>(
                enabled: true,
                child: StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RadioGroup<PlatformType>(
                          groupValue: _selectedPlatform,
                          onChanged: (PlatformType? value) async {
                            if (value != null) {
                              setState(() {
                                _selectedPlatform = value;
                              });
                              Navigator.pop(context);
                              await PlatformManager().setPlatform(value);
                            }
                          },
                          child: Column(
                            children: [
                              RadioListTile<PlatformType>(
                                title: const Text('学习通'),
                                value: PlatformType.chaoxing,
                                dense: true,
                              ),
                              RadioListTile<PlatformType>(
                                title: const Text('雨课堂'),
                                value: PlatformType.rainClassroom,
                                dense: true,
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                      ],
                    );
                  },
                ),
              ),
              // 关于菜单项
              const PopupMenuItem<String>(
                value: 'about',
                child: Row(children: [Text('关于')]),
              ),
            ],
          )
        ],
      ),
      body: _accounts.isEmpty
          ? ListView(
              padding: const EdgeInsets.only(top: 6, bottom: 120),
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              children: [
                if (!_isMultiSelectMode) _buildAddAccountCard(),
                const SizedBox(height: 28),
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.45),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
                        ),
                        child: const Icon(Icons.person_outline_rounded, size: 23, color: GlassColors.faint),
                      ),
                      const SizedBox(height: 12),
                      const Text('还没有账号', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: GlassColors.muted)),
                      const SizedBox(height: 5),
                      const Text('点击上方卡片添加你的第一个账号', style: TextStyle(fontSize: 12, color: GlassColors.faint)),
                    ],
                  ),
                ),
              ],
            )
          : ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(top: 6, bottom: 120),
              header: _isMultiSelectMode ? null : _buildAddAccountCard(),
              itemCount: _accounts.length,
              onReorder: _onReorder,
              onReorderStart: _onReorderStart,
              itemBuilder: (context, index) {
                final user = _accounts[index];
                final isSelected = _selectedAccounts.contains(user.uid);
                final isCurrent = user.uid == _currentAccountId;
                final card = GlassPanel(
                  radius: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  strong: isCurrent,
                  tint: isCurrent ? const Color(0xFFDDE2FF) : null,
                  child: _buildListItemContent(context, user, isSelected, isCurrent),
                );
                if (isCurrent) {
                  // 当前账号不可拖拽，仅需唯一 key
                  return KeyedSubtree(key: ValueKey(user.uid), child: card);
                }
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(user.uid),
                  index: index,
                  child: card
                );
              },
            ),
    );
  }

  // 与账号卡片同尺寸的「添加账号」入口
  Widget _buildAddAccountCard() {
    return GlassPanel(
      radius: 24,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: _showAddAccountSheet,
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: GlassColors.gradient,
                  boxShadow: [
                    BoxShadow(
                      color: GlassColors.accent.withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '添加账号',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: GlassColors.ink),
                    ),
                    SizedBox(height: 3),
                    Text(
                      '二维码 / 验证码 / 密码登录',
                      style: TextStyle(fontSize: 12, color: GlassColors.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: GlassColors.faint),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddAccountSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x55101426),
      builder: (sheetContext) {
        Widget option({
          required IconData icon,
          required List<Color> colors,
          required String title,
          required String subtitle,
          required VoidCallback onTap,
        }) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.white.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  Future.microtask(onTap);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: colors,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.first.withValues(alpha: 0.25),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: GlassColors.ink)),
                            const SizedBox(height: 2),
                            Text(subtitle, style: const TextStyle(fontSize: 12, color: GlassColors.muted)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: GlassColors.faint, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 10),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.97),
                    Colors.white.withValues(alpha: 0.9),
                  ],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.95), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3C48A0).withValues(alpha: 0.24),
                    blurRadius: 34,
                    offset: const Offset(0, -10),
                    spreadRadius: -6,
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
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
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 12, 4, 10),
                    child: Row(
                      children: [
                        Icon(Icons.person_add_alt_1_rounded, size: 18, color: GlassColors.accent),
                        SizedBox(width: 8),
                        Text('添加账号', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: GlassColors.ink)),
                      ],
                    ),
                  ),
                  option(
                    icon: Icons.qr_code_rounded,
                    colors: const [Color(0xFF5B6CFF), Color(0xFF8B5CF6)],
                    title: '二维码登录',
                    subtitle: '使用学习通 App 扫码登录',
                    onTap: _showQRCodeLoginDialog,
                  ),
                  option(
                    icon: Icons.sms_rounded,
                    colors: const [Color(0xFF14B8A6), Color(0xFF22D3EE)],
                    title: '验证码登录',
                    subtitle: '使用手机验证码登录',
                    onTap: _navigateToCaptchaLogin,
                  ),
                  option(
                    icon: Icons.password_rounded,
                    colors: const [Color(0xFFF59E0B), Color(0xFFFB7185)],
                    title: '密码登录',
                    subtitle: '使用手机号与密码登录',
                    onTap: _navigateToPasswordLogin,
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    width: double.infinity,
                    child: GlassSecondaryButton(
                      height: 46,
                      label: '取消',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
