<div align="center">

# ☁️ 云阁 CloudPavilion

基于 **CloudReve V4 API** 的自托管云存储客户端，使用 Flutter 构建。

[![license](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![platform](https://img.shields.io/badge/platform-Android%20%7C%20Linux%20%7C%20Web-green.svg)]()

</div>

云阁是 CloudReve 的第三方客户端，支持浏览、预览、播放、传输云端文件，
兼容标准认证头与自定义认证头的 Cloudreve 站点，多站点 / 多账号自由切换。

## 功能特性

- **文件管理**：目录浏览（列表 / 网格）、排序、面包屑导航、文件详情
- **批量操作**：多选下载、分享、删除、重命名、移动 / 复制
- **收藏文件夹**：与 Cloudreve 网页端侧边栏的固定项同步
- **分类视图**：图片 / 视频 / 音乐 / 文档 四类快捷筛选，图片与视频的画廊按拍摄月份分组
- **在线预览**：图片、视频、音频、PDF、Markdown 与文本在线预览；视频可续播、调速
- **搜索**：按类型过滤，可限定在当前文件夹
- **拖放上传**（桌面 / Web）
- **音乐播放**：后台播放、系统媒体通知栏控制、循环模式、封面缓存
- **电脑同步**：Linux / Windows 端选择文件夹与 Cloudreve 双向同步，手机端在「电脑」页查看与修改
- **照片备份**（Android）：所选相册的照片和视频自动上传，只增不删
- **传输管理**：上传 / 下载后台任务，失败可重试（中断任务重启后标记为失败）
- **回收站**：软删除、恢复、彻底删除、一键清空
- **我的分享**：创建 / 编辑 / 删除分享链接，复制分享地址
- **接收分享**：粘贴他人的链接创建快捷方式（分享失效后随之失效）
- **登录安全**：密码登录（支持两步验证 2FA）、指纹登录、多账号管理、token 自动续期
- **隐私安全**：修改密码、指纹登录账号管理、应用锁
- **体验细节**：深色 / 浅色主题、缓存自动清理、版本更新检查
- **多语言**：English / Español / 中文，默认跟随系统

## 界面预览

| 存储页                       | 分类页                       | 传输页                       |
| ---------------------------- | ---------------------------- | ---------------------------- |
| ![存储页](images/存储页.jpg) | ![分类页](images/分类页.jpg) | ![传输页](images/传输页.jpg) |

| 登录页                       | 用户页                       | 账户管理                         |
| ---------------------------- | ---------------------------- | -------------------------------- |
| ![登录页](images/登录页.jpg) | ![用户页](images/用户页.jpg) | ![账户管理](images/账户管理.jpg) |

| 图片预览                             | 音乐播放器                           |
| ------------------------------------ | ------------------------------------ |
| ![图片预览](images/图片预览效果.jpg) | ![音乐播放器](images/音乐播放器.jpg) |

## 技术栈

- **框架**：Flutter / Dart
- **后端**：CloudReve V4 API（需自建 Cloudreve 服务）
- **音频**：just_audio + audio_service（后台音乐播放与媒体通知栏）
- **缓存**：flutter_cache_manager（缩略图 / 封面磁盘缓存）
- **安全**：flutter_secure_storage（凭据加密存储）、local_auth（生物识别登录）
- **网络**：dio（统一请求拦截、token 自动刷新）

## 环境要求

- Flutter 3.44（发布流程使用 3.44.9）
- Android 7.0（API 24）及以上
- Linux 桌面版需系统安装 mpv
- 自建的 Cloudreve 站点（V4 版本）

## 快速开始

```bash
git clone https://github.com/luis030821/cloud-pavilion.git
cd cloud-pavilion
flutter pub get
flutter run
```

在登录页输入站点地址、邮箱与密码即可使用；也可通过「多账号管理」在多个站点 / 账号间快速切换。

## 构建

```bash
flutter build apk --release
```

APK 输出于 `build/app/outputs/flutter-apk/`。

其他平台：`flutter build linux --release`、`flutter build windows --release`、`flutter build web --release`。
仓库也包含 iOS / macOS 工程，但发布流程不构建它们。

## 更新与发布

新版本通过 GitHub Releases 分发，用户可直接从 Releases 页面下载 Android（APK）、Linux（tar.gz）、Windows（zip）与 Web（tar.gz）版本；Web 版另提供 Docker 镜像，见 `docker/compose.yaml`。

## 已知限制

- 在线预览支持的文件类型有限

## 免责声明

- 本项目为 CloudReve 的**第三方客户端**，与 CloudReve 官方无任何关联，也不代表 CloudReve 官方的立场。
- 部分界面素材、图标、示例图片等可能来源于网络，版权归原作者所有；本项目仅用于学习交流，不用于任何商业用途。
- 如相关素材涉及侵权，请联系 [2126925013@qq.com](mailto:2126925013@qq.com)，我们将在核实后第一时间处理。
- 使用本项目连接任何站点所产生的数据与后果，由使用者自行承担；请遵守所连接站点的服务条款与当地法律法规。

## 开源协议

[MIT](LICENSE)
