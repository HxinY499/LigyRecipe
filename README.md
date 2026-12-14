# 里格菜谱

本地菜谱应用，使用 Flutter、Riverpod、Drift 和 SQLite。界面为中文。包名 `com.ligy.ligy_recipe`。

## 功能

- 菜品档案：菜名、成品照片、食材和用量、小料、分步做法、份数、耗时、简易程度和美味程度。可以新建、查看、编辑、删除。
- 步骤可以配图，也可以加计时。
- 列表按做过次数排序，可按分类筛选，也可按菜名或食材搜索。
- 做菜记录：日期、照片、好吃程度，以及这次改了什么。
- 一道菜可以存多条教程链接。点击后在 Android 上打开对应 App 的页面；没安装时用浏览器打开。

## 运行

```bash
flutter pub get
dart run build_runner build
flutter run -d linux
```

## 检查

```bash
dart format lib test
flutter analyze
flutter test
```

## 数据

菜谱、做菜记录和图片都在本机。数据库是文档目录里的 `ligy_recipe.sqlite`，图片在应用支持目录的 `media` 下。
