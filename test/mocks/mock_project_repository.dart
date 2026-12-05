import 'package:cap_bitz/domain/entities/caption_project.dart';
import 'package:cap_bitz/domain/repositories/project_repository.dart';

import 'mock_seed_data.dart';

class MockProjectRepository implements ProjectRepository {
  MockProjectRepository() : _projects = MockSeedData.initialProjects();

  final List<CaptionProject> _projects;
  final List<MediaVideoItem> _galleryVideos = MockSeedData.galleryVideos();

  @override
  Future<List<CaptionProject>> getRecentProjects() async {
    final sorted = List<CaptionProject>.from(_projects)
      ..sort((a, b) => b.lastEdited.compareTo(a.lastEdited));
    return List.unmodifiable(sorted);
  }

  @override
  Future<List<MediaVideoItem>> getGalleryVideos() async =>
      List.unmodifiable(_galleryVideos);

  @override
  Future<CaptionProject> saveProject(CaptionProject project) async {
    final updated = project.copyWith(lastEdited: DateTime.now());
    final idx = _projects.indexWhere((p) => p.id == updated.id);
    if (idx >= 0) {
      _projects[idx] = updated;
    } else {
      _projects.insert(0, updated);
    }
    return updated;
  }

  @override
  Future<void> deleteProject(String projectId) async {
    _projects.removeWhere((p) => p.id == projectId);
  }
}
