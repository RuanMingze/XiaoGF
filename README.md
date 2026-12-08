# 小工分 iOS 端

家庭劳动积分应用的原生 iOS 实现，两个独立 App：

- **Parent**（家长端）— 总览、审批、清单维护、奖励维护、孩子档案、设置
- **Child**（孩子端）— 首页积分环、做事情、换奖励、记录

后端完全复用已有的 Cloudflare Pages 工程（`functions/api/[[path]].js`），本仓库只包含客户端，不含服务端代码。

## 一、硬约束：没有 WebView

整套界面由 SwiftUI 原生组件绘制，**没有 WKWebView、没有 UIWebView、没有 SFSafariViewController、没有加载任何远程 HTML**。

这一点不是口头承诺，`Scripts/check_project.py` 会在每次 CI 里扫描全部 `*.swift`，出现 `WKWebView` / `UIWebView` / `WebKit` / `SFSafariViewController` 任一字符串即判定失败，构建不会产出 ipa。

玻璃质感来自系统材质：

- iOS 26 及以上：`glassEffect(_:in:)` + `GlassEffectContainer`，即 Liquid Glass，真实折射其背后的壁纸与内容，支持 `.interactive()` 的触摸形变。
- iOS 17 – 25：自动降级为 `.ultraThinMaterial` + 描边 + 阴影，视觉同族但无折射。
- 用 Xcode 16 构建时（SDK < 26）：构建脚本自动追加 `-DNO_LIQUID_GLASS`，`Glass.swift` 里 `#if !NO_LIQUID_GLASS` 包围的 iOS 26 代码不参与编译，其余降级分支照常工作。

## 二、目录

```
SmallPoints.xcodeproj/         由 Scripts/gen_pbxproj.py 生成的工程文件（objectVersion 56），两个 target
                                project.pbxproj 不入库，克隆后先跑一次脚本再打开
Shared/                        两个 App 共用：模型、网络、玻璃、组件、会话
  Models.swift                 与后端 JSON 一一对应的 Codable 模型
  APIClient.swift              无状态 REST 客户端，Bearer 鉴权
  SessionStore.swift           @MainActor 的唯一状态与动作入口，乐观更新 + 失败回滚
  Keychain.swift               token 存钥匙串，不进 UserDefaults
  DayKey.swift                 固定 UTC+8 切日，与后端 todayKey() 对齐
  DesignSystem.swift           主题令牌（米纸 / 明亮 / 夜间）
  Glass.swift                  Liquid Glass 封装与降级
  Components.swift             按钮、环、徽标、空态、横幅
  AppBackground.swift          壁纸层 + 点阵底纹 + 1600px 压缩存储
  LoginView.swift              家庭名 + 密钥配对页
Parent/                        家长端 6 个视图
Child/                         孩子端 5 个视图
Resources/Parent|Child/        两套 Info.plist 与 Assets.xcassets（图标 1024、AccentColor）
Scripts/
  gen_pbxproj.py               生成 project.pbxproj（改源文件列表后重跑）
  check_project.py             工程结构与「无 WebView」自检
  lint_swift.py                括号、全角标点等轻量检查
  build-unsigned-ipa.sh        macOS 上出两个未签名 ipa
.github/workflows/
  ios-unsigned-build.yml       GitHub Actions：自检 + 构建 + 上传 ipa
```

## 三、构建

### 路径 A：GitHub Actions（本机没有 Mac 时唯一的闭环）

推代码到 `main` 触发，或在 Actions 页手动 `Run workflow`。workflow 每一步都先跑 `gen_pbxproj.py` 生成工程、再跑 `make_icon.py` 生成图标，然后才校验与编译：

- `runner` 输入：`macos-15`（Xcode 16，无液态玻璃）或 `macos-26`（Xcode 26，真液态玻璃）
- 产物：`xiaogongfen-parent-unsigned.ipa`、`xiaogongfen-child-unsigned.ipa`，在本次运行的 Artifacts 里

### 路径 B：本地 macOS

```bash
cd 小工分-iOS
python3 Scripts/gen_pbxproj.py
python3 Scripts/make_icon.py
bash Scripts/build-unsigned-ipa.sh
```

前两步必须执行：工程文件与 1024 图标都由脚本生成，仓库里没有二进制与 pbxproj，直接 `open SmallPoints.xcodeproj` 会打不开。

脚本会先用 `xcrun --sdk iphoneos --show-sdk-version` 判断 SDK 是否 >= 26，再决定是否降级材质；随后以 `CODE_SIGNING_ALLOWED=NO` 编出两个 `.app`，装进 `Payload/` 压成 ipa，放在 `dist/`。

## 四、装到设备

ipa 未签名，iOS 不会直接安装，必须自签：

1. SideStore / AltStore：导入 ipa，用自己的 Apple ID 签，每 7 天续签一次
2. Sideloadly（需电脑）：插入 iPad，导入 ipa，填 Apple ID
3. 自带 Xcode：把 `DEVELOPMENT_TEAM` 改成你的团队，直接 Run

免费开发者账号的限制（同一团队最多 3 个 App、每次签名 7 天有效、需要设备 UDID 注册）来自 Apple，客户端代码无法绕过。

## 五、实现说明

**为了解决「没有 Mac、却要拿到能装进 iPad 的原生 App」这个硬件约束**，我们采用「手写 Xcode 工程 + GitHub Actions macOS runner 编包 + 未签名 ipa 交给 SideStore 自签」的方案；当前实现可以完成全部业务功能（配对、记账、审批、清单、奖励、档案、设置、连击奖励）并产出两个独立 ipa；这套方案适合「家庭自用、单设备交付、不想碰证书链」的规模；它的边界是「无法自动签名、每 7 天要手动续一次、无法上架 App Store」，后续想要「自动续签与远程安装」，可以按「接入 SideStore 的刷新守护 + 配置 AltStore 源」增量扩展，不用推翻现有工程。

**为了解决「玻璃质感需要真实背景与真实交互，Web 侧只能模拟」这个表现力约束**，我们采用「SwiftUI 全原生视图 + iOS 26 Liquid Glass 系统材质」的方案；当前实现可以完成滚动跟随的折射、卡片相邻时的形变融合、按下时的物理反馈；这套方案适合「以 iPad 为主力设备、系统版本较新」的规模；它的边界是「iOS 26 以下的设备只能拿到降级材质、老系统没有折射」；后续想要「更强的材质自定义」，可以按「`UIGlassEffect` 的 tint 与 `isInteractive` 参数逐步开放到设置页」增量扩展，不用推翻现有代码。

**为了解决「孩子点击后不愿等网络」这个体验约束**，我们采用「先改本地快照立即重绘、再发请求、失败按记录 id 回滚并同步退分」的方案；当前实现可以完成零等待的记账与兑换；这套方案适合「家庭内网或弱网环境」的规模；它的边界是「并发重复点击由 `busyKeys` 拦截、同一账号多设备同时写仍以服务端返回的分数为准」；后续想要「离线队列」，可以按「本地待发队列 + 恢复后重放」增量扩展，不用推翻现有架构。

**为了解决「token 不能落在明文存储里」这个安全约束**，我们采用「钥匙串 `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` 存会话、快照只缓存到 Caches」的方案；当前实现可以完成重启后免登录与离线只读；这套方案适合「单人多设备各签一份」的规模；它的边界是「更换密钥后其他设备会被踢下线、需要重新配对」；后续想要「多家庭切换」，可以按「钥匙串里存多份 StoredSession」增量扩展。

## 六、已知边界

- 本仓库的 Swift 代码在 Linux 上只做过结构与语法自检，**类型检查与真机行为以 GitHub Actions 的 `xcodebuild` 为准**。
- 家长端与孩子端共用同一套接口，服务端 `role` 决定权限；孩子端没有审批入口。
- 壁纸只在本地保存，不上传服务端，换设备需要重新选。
- `recordRow.status` 的 `pending / done / rejected` 三态与 H5 版完全一致，历史数据通用。
