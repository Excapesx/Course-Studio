<div align="center">
  <img src="images/logo.png" width="108" alt="Course Studio Logo" />

  <h1>Course Studio · 课程助手</h1>

  **面向学习通与雨课堂的全平台课程管理客户端**

  多账号协同 · 课堂自动化 · AI 自动答题 · Aurora 液态玻璃设计

  [![Flutter](https://img.shields.io/badge/Flutter-3.41.8-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
  [![Dart](https://img.shields.io/badge/Dart-%E2%89%A53.11-0175C2?logo=dart&logoColor=white)](https://dart.dev)
  [![License](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
  [![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Windows%20%7C%20HarmonyOS-lightgrey)](#平台支持)
  [![Fork of](https://img.shields.io/badge/Fork%20of-AneryCoft%2Fcourse__helper-181717?logo=github)](https://github.com/AneryCoft/course_helper)

</div>

![Course Studio 液态玻璃界面预览](images/screenshot/liquid_glass_preview.jpg)

> **Course Studio** 基于 [AneryCoft/course_helper](https://github.com/AneryCoft/course_helper) 演进，在完整保留上游能力的基础上，新增 **AI 自动答题**、**一键导出 PPTX** 与 **Aurora 液态玻璃 UI**，让网课管理更省心、更高效。

---

## 核心亮点

| 能力 | 说明 |
|------|------|
| **AI 自动答题** | 接入任意 OpenAI 兼容接口。雨课堂发布题目后自动识别题型、调用大模型作答并提交全部账号，支持延时卡点提交与图片题识别；学习通随堂练习提供「AI 答题」一键补全缺失答案。 |
| **一键导出 PPTX** | 将雨课堂课件所有页面打包为 `.pptx` 文件，16:9 满屏保留原版式，无需再逐页保存照片，导出后可直接通过系统分享发送或保存。 |
| **Aurora 液态玻璃 UI** | 全局奶白极光背景 + 半透明磨砂玻璃卡片：背景模糊、饱和度增强、高光描边、顶部镜面反射与悬浮玻璃 Dock，视觉轻盈通透。 |
| **多账号协同** | 一次操作同步多个账号，支持账号分组、排序与批量选择，答题、签到、选人等场景全覆盖。 |

---

## 功能清单

### 学习通

| 功能 | 状态 | 说明 |
|------|:----:|------|
| 签到 | 支持 | 普通 / 手势 / 二维码 / 位置 / 验证码，五种签到均可设置 |
| 选人 | 支持 | 被选中时实时通知 |
| 主题讨论 | 支持 | 自动回复与参与讨论 |
| 评分 | 支持 | 批量完成同伴互评 |
| 投票 / 问卷 | 支持 | 按配置自动作答 |
| 随堂练习 | 支持 | 自动提交已有答案；缺失答案可由 AI 补全 |
| 群聊签到 | 支持 | 查看参与列表 |
| IM 协议 | 支持 | 接收课堂通知与消息 |
| 作业 | 规划中 | — |

### 雨课堂

| 功能 | 状态 | 说明 |
|------|:----:|------|
| 动态二维码签到 | 支持 | — |
| 位置签到 | 支持 | — |
| PPT 展示 | 支持 | 完整查看 PPT，并支持一键导出为 `.pptx` |
| 课堂答题 | 支持 | 支持延时提交、AI 自动答题与图片题 |

---

## AI 自动答题指南

### 1. 配置模型

进入 **课程页 → 右上角 ⚙ → 全局设置**，填写：

| 配置项 | 说明 | 示例 |
|--------|------|------|
| API 地址 | OpenAI 兼容的 `/chat/completions` 接口，只填域名或 `/v1` 前缀也可自动补全 | `https://api.openai.com/v1/chat/completions` |
| API Key | 你的模型服务密钥 | `sk-...` |
| 模型名称 | 支持视觉的模型可处理图片题 | `gpt-4o-mini` / `qwen-vl-max` / `glm-4v` |

配置完成后点击 **「测试连接」** 验证，再点击 **「保存设置」**。

### 2. 答题模式

- **雨课堂自动答题**：打开「开启自动答题」开关。发布题目后，程序会自动把题干与选项交给模型，解析返回的 JSON 答案，回填并提交给所有账号。
  - 选项为图片时，请同时打开 **「强制发送 PPT 图片给 AI」**（需使用视觉模型）。
  - **延时答题 · 卡点提交**：填写「倒计时还剩多少时间开始答」。例如总限时 120 秒，填 `1 分 0 秒`，则倒计时剩余 60 秒时开始作答；填 `0 秒` 表示收到题立刻作答。
- **学习通随堂练习**：在练习页点击右上角 ✨ 按钮即可。仅对缺少答案的题目调用模型，不会覆盖已有答案。

---

## 界面预览

| 账号管理 | 课程列表 | 课程设置 | 签到功能 |
|---------|---------|---------|---------|
| ![账号管理](images/screenshot/accounts.jpg) | ![课程列表](images/screenshot/courses.jpg) | ![课程设置](images/screenshot/course_setting.jpg) | ![签到功能](images/screenshot/sign_in.jpg) |

---

## 平台支持

| 平台 | 状态 | 说明 |
|------|:----:|------|
| Android | 可用 | 在 Release 中获取安装包，或自行构建 |
| iOS | 未签名 | 需自行签名后安装 |
| Windows | 需自行构建 | 部分功能（如扫描二维码）暂不可用 |
| HarmonyOS | 需自行构建 | 可使用 HarmonyFlutterSDK 构建 |

---

## 快速开始

### 环境要求

- Flutter `3.41.8`（stable channel）
- Dart `>= 3.11`
- JDK `17`
- Android SDK `37`（Build-Tools `37.0.0`）

### 构建 Android 安装包

```bash
flutter pub get

# 通用 Release 包
flutter build apk --release

# 或按 ABI 拆分，减小单包体积
flutter build apk --release --split-per-abi
```

产物位于 `build/app/outputs/flutter-apk/`。

Release 签名需在 `android/key.properties` 中配置 `storePassword`、`keyPassword`、`keyAlias`、`storeFile`（该文件与 keystore 已加入 `.gitignore`，不会被提交）。

### 项目结构

```text
lib/
├── ai/              # 大模型客户端与答题求解器（OpenAI 兼容）
├── api/             # 学习通 / 雨课堂协议实现
├── models/          # 数据模型
├── pages/           # 页面（课程、账号、随堂练习、雨课堂、设置等）
├── session/         # 账号与 Cookie 会话管理
├── ui/              # Aurora 液态玻璃设计系统（glass.dart）
├── utils/           # 日志、存储、PPTX 导出等工具
└── main.dart        # 应用入口与全局主题
```

---

## 致谢

- [AneryCoft/course_helper](https://github.com/AneryCoft/course_helper)：上游项目
- [Yuuki](https://github.com/SoyBeanMilkx)：提供学习通脱壳包
- [CookiesHax](https://github.com/CookiesHax)：提供基础数据包

## 声明与许可

本项目仅供学习交流使用，开发者不对使用过程中的任何后果承担责任。

本项目采用 **GNU General Public License v3.0** 许可。你有权使用、修改和分发本代码，但必须严格遵守 GPL v3 条款：任何分发行为（包括但不限于提供二进制文件、托管源码、作为服务运行）都必须同时提供完整的对应源代码，并保留原始版权声明。

> 违反 GPL 协议可能导致法律诉讼。如果你不确定自己的使用方式是否符合协议，请查阅 GPL v3 官方全文或咨询法律专业人士。
