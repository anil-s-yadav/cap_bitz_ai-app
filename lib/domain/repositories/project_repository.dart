import '../entities/caption_project.dart';

abstract interface class ProjectRepository {
  Future<List<CaptionProject>> getRecentProjects();
  Future<List<MediaVideoItem>> getGalleryVideos();
  Future<CaptionProject> saveProject(CaptionProject project);
  Future<void> deleteProject(String projectId);
}
