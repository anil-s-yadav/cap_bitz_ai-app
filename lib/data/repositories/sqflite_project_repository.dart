import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/caption_cue.dart';
import '../../domain/entities/caption_project.dart';
import '../../domain/entities/caption_style_config.dart';
import '../../domain/repositories/project_repository.dart';
import '../datasources/media_probe_service.dart';

/// SQLite-backed repository storing user caption projects and imported local videos.
class SqfliteProjectRepository implements ProjectRepository {
  SqfliteProjectRepository({required this._mediaProbeService});

  final MediaProbeService _mediaProbeService;
  Database? _db;

  Future<Database> _getDb() async {
    if (_db != null && _db!.isOpen) return _db!;

    final dbRoot = await getDatabasesPath();
    final dbPath = p.join(dbRoot, 'capbitz_studio.db');
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE projects (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            video_path TEXT NOT NULL,
            duration_ms INTEGER NOT NULL,
            width INTEGER NOT NULL,
            height INTEGER NOT NULL,
            language_code TEXT NOT NULL,
            density TEXT NOT NULL,
            model_id TEXT NOT NULL,
            cues_json TEXT NOT NULL,
            style_json TEXT NOT NULL,
            last_edited_ms INTEGER NOT NULL,
            scene_kind TEXT NOT NULL,
            headline_banner TEXT,
            thumbnail_path TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE imported_videos (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            file_path TEXT NOT NULL UNIQUE,
            duration_ms INTEGER NOT NULL,
            width INTEGER NOT NULL,
            height INTEGER NOT NULL,
            scene_kind TEXT NOT NULL,
            suggested_language_code TEXT NOT NULL,
            has_audio_track INTEGER NOT NULL,
            thumbnail_path TEXT,
            imported_at_ms INTEGER NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Remove legacy pre-seeded sample projects while keeping user work intact.
          const legacySeedPaths = {
            'proj_1': '/storage/emulated/0/Movies/11000_volts_reel.mp4',
            'proj_2': '/storage/emulated/0/DCIM/Camera/creator_hook.mp4',
            'proj_3': '/storage/emulated/0/DCIM/Camera/mumbai_vlog.mp4',
            'proj_4': '/storage/emulated/0/Movies/studio_tour.mp4',
          };
          for (final entry in legacySeedPaths.entries) {
            await db.delete(
              'projects',
              where: 'id = ? AND video_path = ?',
              whereArgs: [entry.key, entry.value],
            );
          }
        }
      },
    );
    return _db!;
  }

  /// Probes and persists a real video picked from device gallery or files.
  Future<MediaVideoItem> importLocalVideo(
    String filePath, {
    String suggestedLanguageCode = 'auto',
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw StateError('Selected video file could not be found on device.');
    }

    final probe = await _mediaProbeService.probeVideo(filePath);
    final thumbPath = await _mediaProbeService.ensureThumbnail(
      filePath,
      seekMs: (probe.durationMs * 0.15).round().clamp(100, 1500),
    );
    final baseName = p.basenameWithoutExtension(filePath).trim();
    final title = baseName.isEmpty ? 'Imported Video' : baseName;
    final id = 'vid_${DateTime.now().millisecondsSinceEpoch}';

    final db = await _getDb();
    final existingRows = await db.query(
      'imported_videos',
      where: 'file_path = ?',
      whereArgs: [filePath],
      limit: 1,
    );

    final item = MediaVideoItem(
      id: existingRows.isNotEmpty ? existingRows.first['id'] as String : id,
      title: title,
      filePath: filePath,
      durationMs: probe.durationMs,
      width: probe.width,
      height: probe.height,
      sceneKind: MockSceneKind.streetVlog,
      suggestedLanguageCode: suggestedLanguageCode,
      hasAudioTrack: probe.hasAudioTrack,
      thumbnailPath: thumbPath,
    );

    await db.insert(
      'imported_videos',
      _videoToRow(item),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return item;
  }

  @override
  Future<List<CaptionProject>> getRecentProjects() async {
    final db = await _getDb();
    final rows = await db.query('projects', orderBy: 'last_edited_ms DESC');
    return rows.map(_rowToProject).toList();
  }

  @override
  Future<List<MediaVideoItem>> getGalleryVideos() async {
    final db = await _getDb();
    final rows = await db.query(
      'imported_videos',
      orderBy: 'imported_at_ms DESC',
    );
    final valid = <MediaVideoItem>[];
    for (final row in rows) {
      final path = row['file_path'] as String;
      if (await File(path).exists()) {
        valid.add(_rowToVideo(row));
      } else {
        await db.delete(
          'imported_videos',
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }
    return valid;
  }

  @override
  Future<CaptionProject> saveProject(CaptionProject project) async {
    final db = await _getDb();
    var thumbPath = project.thumbnailPath;
    if (thumbPath == null && await File(project.videoPath).exists()) {
      thumbPath = await _mediaProbeService.ensureThumbnail(project.videoPath);
    }
    final toSave = thumbPath != null && thumbPath != project.thumbnailPath
        ? project.copyWith(thumbnailPath: thumbPath)
        : project;
    await db.insert(
      'projects',
      _projectToRow(toSave),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return toSave;
  }

  @override
  Future<void> deleteProject(String projectId) async {
    final db = await _getDb();
    await db.delete('projects', where: 'id = ?', whereArgs: [projectId]);
  }

  Map<String, Object?> _projectToRow(CaptionProject pItem) => {
    'id': pItem.id,
    'title': pItem.title,
    'video_path': pItem.videoPath,
    'duration_ms': pItem.durationMs,
    'width': pItem.width,
    'height': pItem.height,
    'language_code': pItem.languageCode,
    'density': pItem.density.name,
    'model_id': pItem.modelId,
    'cues_json': jsonEncode(pItem.cues.map(_cueToMap).toList()),
    'style_json': jsonEncode(_styleToMap(pItem.style)),
    'last_edited_ms': pItem.lastEdited.millisecondsSinceEpoch,
    'scene_kind': pItem.sceneKind.name,
    'headline_banner': pItem.headlineBanner,
    'thumbnail_path': pItem.thumbnailPath,
  };

  CaptionProject _rowToProject(Map<String, Object?> row) {
    final cuesRaw = jsonDecode(row['cues_json'] as String) as List<dynamic>;
    final styleRaw =
        jsonDecode(row['style_json'] as String) as Map<String, dynamic>;
    final densityName = row['density'] as String;
    final sceneName = row['scene_kind'] as String;

    return CaptionProject(
      id: row['id'] as String,
      title: row['title'] as String,
      videoPath: row['video_path'] as String,
      durationMs: row['duration_ms'] as int,
      width: row['width'] as int,
      height: row['height'] as int,
      languageCode: row['language_code'] as String,
      density: CaptionDensity.values.firstWhere(
        (d) => d.name == densityName,
        orElse: () => CaptionDensity.shortFormReels,
      ),
      modelId: row['model_id'] as String,
      cues: cuesRaw
          .map((e) => _mapToCue(Map<String, dynamic>.from(e as Map)))
          .toList(),
      style: _mapToStyle(styleRaw),
      lastEdited: DateTime.fromMillisecondsSinceEpoch(
        row['last_edited_ms'] as int,
      ),
      sceneKind: MockSceneKind.values.firstWhere(
        (s) => s.name == sceneName,
        orElse: () => MockSceneKind.streetVlog,
      ),
      headlineBanner: row['headline_banner'] as String?,
      thumbnailPath: row['thumbnail_path'] as String?,
    );
  }

  Map<String, Object?> _videoToRow(MediaVideoItem item) => {
    'id': item.id,
    'title': item.title,
    'file_path': item.filePath,
    'duration_ms': item.durationMs,
    'width': item.width,
    'height': item.height,
    'scene_kind': item.sceneKind.name,
    'suggested_language_code': item.suggestedLanguageCode,
    'has_audio_track': item.hasAudioTrack ? 1 : 0,
    'thumbnail_path': item.thumbnailPath,
    'imported_at_ms': DateTime.now().millisecondsSinceEpoch,
  };

  MediaVideoItem _rowToVideo(Map<String, Object?> row) {
    final sceneName = row['scene_kind'] as String;
    return MediaVideoItem(
      id: row['id'] as String,
      title: row['title'] as String,
      filePath: row['file_path'] as String,
      durationMs: row['duration_ms'] as int,
      width: row['width'] as int,
      height: row['height'] as int,
      sceneKind: MockSceneKind.values.firstWhere(
        (s) => s.name == sceneName,
        orElse: () => MockSceneKind.streetVlog,
      ),
      suggestedLanguageCode: row['suggested_language_code'] as String,
      hasAudioTrack: (row['has_audio_track'] as int) == 1,
      thumbnailPath: row['thumbnail_path'] as String?,
    );
  }

  Map<String, dynamic> _cueToMap(CaptionCue cue) => {
    'id': cue.id,
    'startMs': cue.startMs,
    'endMs': cue.endMs,
    'text': cue.text,
    'words': cue.words
        .map((w) => {'word': w.word, 'startMs': w.startMs, 'endMs': w.endMs})
        .toList(),
  };

  CaptionCue _mapToCue(Map<String, dynamic> map) {
    final wordsList = (map['words'] as List<dynamic>? ?? const []).map((w) {
      final wm = Map<String, dynamic>.from(w as Map);
      return WordTiming(
        word: wm['word'] as String,
        startMs: wm['startMs'] as int,
        endMs: wm['endMs'] as int,
      );
    }).toList();
    return CaptionCue(
      id: map['id'] as String,
      startMs: map['startMs'] as int,
      endMs: map['endMs'] as int,
      text: map['text'] as String,
      words: wordsList,
    );
  }

  Map<String, dynamic> _styleToMap(CaptionStyleConfig s) => {
    'preset': s.preset.name,
    'fontSize': s.fontSize,
    'textColor': s.textColor.toARGB32(),
    'highlightColor': s.highlightColor.toARGB32(),
    'outlineColor': s.outlineColor.toARGB32(),
    'hasOutline': s.hasOutline,
    'hasShadow': s.hasShadow,
    'backgroundOpacity': s.backgroundOpacity,
    'isUppercase': s.isUppercase,
    'verticalPosition': s.verticalPosition,
  };

  CaptionStyleConfig _mapToStyle(Map<String, dynamic> map) {
    final presetName = map['preset'] as String? ?? 'pillBackground';
    return CaptionStyleConfig(
      preset: CaptionPreset.values.firstWhere(
        (pItem) => pItem.name == presetName,
        orElse: () => CaptionPreset.pillBackground,
      ),
      fontSize: (map['fontSize'] as num?)?.toDouble() ?? 21.0,
      textColor: Color(map['textColor'] as int? ?? Colors.white.toARGB32()),
      highlightColor: Color(map['highlightColor'] as int? ?? 0xFF34D399),
      outlineColor: Color(
        map['outlineColor'] as int? ?? Colors.black.toARGB32(),
      ),
      hasOutline: map['hasOutline'] as bool? ?? false,
      hasShadow: map['hasShadow'] as bool? ?? true,
      backgroundOpacity: (map['backgroundOpacity'] as num?)?.toDouble() ?? 0.80,
      isUppercase: map['isUppercase'] as bool? ?? false,
      verticalPosition: (map['verticalPosition'] as num?)?.toDouble() ?? 0.74,
    );
  }
}
