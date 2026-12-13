# 里格菜谱

本地菜谱应用，使用 Flutter、Riverpod、Drift 和 SQLite。界面为中文。

工程从 LigyTally 2.1.9（`ada0eff`）的源码快照改出，保留它的工程结构、状态管理、本地数据库、主题和组件，以及 Android 与 Linux 桌面的运行方式。这是独立应用，包名 `com.ligy.ligy_recipe`。

## 第一版

- 菜品档案：菜名、成品照片、食材和用量、分步做法、份数、耗时、难度。可以新建、查看、编辑、删除。
- 步骤可以配图，也可以加计时。在步骤上开始、暂停和重置倒计时。
- 用标签整理，预设了菜系、荤素、餐次和特点（含快手菜），也可以自己加标签。列表按菜名和食材搜索，并按标签和想做、常做、做过筛选。
- 做菜记录：日期、照片、好吃程度，以及这次改了什么。记一笔之后这道菜会标成做过。
- 想做、常做、做过可以分别标记。
- 一道菜可以存多条教程链接。每条记下平台、标题、原始分享地址和解析后的页面地址。点击后在 Android 上打开对应 App 的那条页面；没安装时用浏览器打开页面地址。其他 App 把链接分享进来时，可以选择存进已有菜品或新建一道菜。桌面上用「添加来源」粘贴链接。

这一版没有按人数换算用量、购物清单、做饭模式、备份和导出，也没有应用内更新。

## 运行

```bash
flutter pub get
dart run build_runner build
flutter run -d linux
```

Android：

```bash
flutter run
flutter build apk --debug
```

调试包在 `build/app/outputs/flutter-apk/app-debug.apk`。

## 检查

```bash
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
```

## 数据

菜谱、标签、做菜记录和图片都在本机。数据库是文档目录里的 `ligy_recipe.sqlite`，图片在应用支持目录的 `media` 下。卸载应用会删掉这些数据。
