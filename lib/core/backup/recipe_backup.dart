import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../media/image_storage.dart';

typedef _Rows = Map<String, List<Map<String, dynamic>>>;
typedef BackupSummary = ({int recipes, int logs, int images, DateTime date});

const _signature = 'LIGY0001';
const _maxHeader = 64 * 1024 * 1024;
const _digestSize = 32;
const _invalid = FormatException('备份不完整或格式不正确，原有菜谱已保留。');

// 包头、数据表与图片长度清单、按顺序写入的原始图片，最后 32 字节校验整个文件。
// 照片已经压缩过，直接流式复制，避免把整本相册放进内存。
Future<List<int>> _digest(File file, int length) => Isolate.run(
  () async => (await sha256.bind(file.openRead(0, length)).single).bytes,
);

class _Contents {
  _Contents(this.date, this.tables, this.sizes);
  final DateTime date;
  final _Rows tables;
  final Map<String, int> sizes;
  BackupSummary get summary => (
    recipes: tables['recipes']!.length,
    logs: tables['cook_logs']!.length,
    images: sizes.length,
    date: date,
  );
}

class RecipeBackup {
  RecipeBackup(this.db, this.storage);
  final AppDatabase db;
  final ImageStorage storage;

  Future<_Rows> _snapshot() async => {
    for (final table in db.allTables)
      table.actualTableName: [
        for (final row
            in await db
                .customSelect('SELECT * FROM "${table.actualTableName}"')
                .get())
          row.data,
      ],
  };

  // 只允许本应用写入的相对路径，且照片必须归属于对应的菜谱或记录。
  Map<String, String> _images(_Rows rows, [Map<String, String>? replace]) {
    final owners = <String, String>{};
    void collect(String table, String column, String owner) {
      for (final row in rows[table]!) {
        final path = row[column] as String?;
        if (path == null) continue;
        final id = row[owner] as String;
        if (!RegExp(
              r'^media/[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+\.jpg$',
            ).hasMatch(path) ||
            path.split('/')[1] != id) {
          throw _invalid;
        }
        owners[path] = id;
        if (replace != null) row[column] = replace[path]!;
      }
    }

    collect('recipes', 'cover_path', 'id');
    collect('steps', 'image_path', 'recipe_id');
    collect('cook_log_photos', 'image_path', 'cook_log_id');
    return owners;
  }

  Future<BackupSummary> exportTo(File destination) async {
    final rows = await db.transaction(_snapshot);
    final sizes = <String, int>{};
    final root = await storage.supportRoot();
    for (final path in _images(rows).keys) {
      final file = File(p.join(root, path));
      if (!await file.exists() || await file.length() == 0) {
        throw const FormatException('有照片无法读取，请检查菜谱和下厨记录后再备份。');
      }
      sizes[path] = await file.length();
    }
    final contents = _Contents(DateTime.now(), rows, sizes);
    final json = utf8.encode(
      jsonEncode({
        'schema': db.schemaVersion,
        'created': contents.date.toIso8601String(),
        'tables': rows,
        'photos': sizes,
      }),
    );
    if (json.length > _maxHeader) throw const FormatException('菜谱文字数据过大');
    final sink = destination.openWrite();
    try {
      sink.add(ascii.encode(_signature));
      sink.add((ByteData(4)..setUint32(0, json.length)).buffer.asUint8List());
      sink.add(json);
      for (final path in sizes.keys) {
        await sink.addStream(File(p.join(root, path)).openRead());
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    final length = await destination.length();
    if (length !=
        12 + json.length + sizes.values.fold<int>(0, (a, b) => a + b)) {
      throw _invalid;
    }
    await destination.writeAsBytes(
      await _digest(destination, length),
      mode: FileMode.append,
      flush: true,
    );
    return contents.summary;
  }

  void _validate(_Rows tables) {
    if (tables.length != db.allTables.length) throw _invalid;
    for (final table in db.allTables) {
      final rows = tables[table.actualTableName];
      if (rows == null) throw _invalid;
      for (final row in rows) {
        if (row.length != table.$columns.length) throw _invalid;
        for (final c in table.$columns) {
          final key = c.$name;
          final value = row[key];
          if (!row.containsKey(key)) throw _invalid;
          if (value == null && c.$nullable) continue;
          if (c.type == DriftSqlType.string
              ? value is! String
              : value is! int) {
            throw _invalid;
          }
          if (c.type == DriftSqlType.bool && value != 0 && value != 1) {
            throw _invalid;
          }
          if (key == 'id' &&
              !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(value as String)) {
            throw _invalid;
          }
        }
      }
    }
    final categories = tables['dish_categories']!;
    if (!categories.any((r) => r['id'] == 'other' && r['name'] == '其他')) {
      throw _invalid;
    }
    final ids = categories.map((r) => r['id']).toSet();
    for (final row in tables['recipes']!) {
      if (!ids.contains(row['category']) || (row['servings'] as int) < 1) {
        throw _invalid;
      }
    }
    for (final log in tables['cook_logs']!) {
      if (DateTime.tryParse(log['cooked_on'] as String) == null) throw _invalid;
    }
  }

  Future<_Contents> _read(File file) async {
    final length = await file.length() - _digestSize;
    if (length < 12) throw _invalid;
    final data = await file.open();
    try {
      if (ascii.decode(await data.read(8), allowInvalid: true) != _signature) {
        throw const FormatException('请选择里格菜谱导出的 .ligy 备份文件。');
      }
      final size = ByteData.sublistView(await data.read(4)).getUint32(0);
      if (size > _maxHeader || size + 12 > length) throw _invalid;
      final header = await data.read(size);
      await data.setPosition(length);
      if (Digest(await data.read(_digestSize)) !=
          Digest(await _digest(file, length))) {
        throw _invalid;
      }
      final json = jsonDecode(utf8.decode(header)) as Map<String, dynamic>;
      if (json['schema'] != db.schemaVersion) {
        throw const FormatException('此版本暂不支持该备份，请核对应用版本。');
      }
      final rows = <String, List<Map<String, dynamic>>>{
        for (final e in (json['tables'] as Map<String, dynamic>).entries)
          e.key: List<Map<String, dynamic>>.from(e.value as List),
      };
      _validate(rows);
      final photos = Map<String, int>.from(json['photos'] as Map);
      final paths = _images(rows);
      var remaining = length - 12 - size;
      for (final entry in photos.entries) {
        if (!paths.containsKey(entry.key) ||
            entry.value <= 0 ||
            entry.value > remaining) {
          throw _invalid;
        }
        remaining -= entry.value;
      }
      if (remaining != 0 || paths.length != photos.length) throw _invalid;
      return _Contents(DateTime.parse(json['created'] as String), rows, photos);
    } on TypeError {
      throw _invalid;
    } finally {
      await data.close();
    }
  }

  Future<BackupSummary> inspect(File source) async =>
      (await _read(source)).summary;

  // 先用新的文件名写照片，事务提交后再回收旧照片。终止或回滚不会覆盖原图。
  Future<void> restore(File source) async {
    final incoming = await _read(source);
    final root = await storage.supportRoot();
    final newPaths = <String, String>{};
    final owners = _images(incoming.tables);
    final stale = <String>{};
    var offset =
        await source.length() -
        _digestSize -
        incoming.sizes.values.fold<int>(0, (a, b) => a + b);
    var committed = false;
    try {
      for (final entry in incoming.sizes.entries) {
        final path = 'media/${owners[entry.key]}/${const Uuid().v4()}.jpg';
        final output = File(p.join(root, path));
        await output.parent.create(recursive: true);
        await output.create(exclusive: true);
        newPaths[entry.key] = path;
        final end = offset + entry.value;
        await source.openRead(offset, end).pipe(output.openWrite());
        if (await output.length() != entry.value) throw _invalid;
        offset = end;
      }
      _images(incoming.tables, newPaths);
      await db.transaction(() async {
        stale.addAll(_images(await _snapshot()).keys);
        final tables = db.allTables.toList();
        await db.batch((batch) {
          for (final table in tables.reversed) {
            batch.deleteAll(table);
          }
          for (final table in tables) {
            // SQL 标识符仅来自本地 Drift 定义。
            final fields = table.$columns
                .map((column) => column.$name)
                .toList();
            final placeholders = List.filled(fields.length, '?').join(',');
            final sql =
                'INSERT INTO "${table.actualTableName}" (${fields.join(',')}) VALUES ($placeholders)';
            for (final row in incoming.tables[table.actualTableName]!) {
              batch.customStatement(sql, [
                for (final field in fields) row[field],
              ]);
            }
          }
        });
        if ((await db.customSelect('PRAGMA foreign_key_check').get())
            .isNotEmpty) {
          throw _invalid;
        }
      });
      committed = true;
    } finally {
      for (final path in committed ? stale : newPaths.values) {
        try {
          await storage.deleteFile(path);
          await storage.deleteFile(
            path.replaceFirst(RegExp(r'\.jpg$'), '_thumb.jpg'),
          );
        } on FileSystemException {
          // 数据已提交或回滚，清理缓存失败不会改变恢复结果。
        }
      }
    }
  }
}
