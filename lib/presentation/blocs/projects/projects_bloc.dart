import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/caption_project.dart';
import '../../../domain/repositories/project_repository.dart';

enum ProjectFilter { all, reels, hindi, english }

sealed class ProjectsEvent extends Equatable {
  const ProjectsEvent();

  @override
  List<Object?> get props => [];
}

final class LoadProjectsRequested extends ProjectsEvent {
  const LoadProjectsRequested();
}

final class SaveProjectRequested extends ProjectsEvent {
  const SaveProjectRequested(this.project);
  final CaptionProject project;

  @override
  List<Object?> get props => [project];
}

final class DeleteProjectRequested extends ProjectsEvent {
  const DeleteProjectRequested(this.projectId);
  final String projectId;

  @override
  List<Object?> get props => [projectId];
}

final class FilterProjectsChanged extends ProjectsEvent {
  const FilterProjectsChanged(this.filter);
  final ProjectFilter filter;

  @override
  List<Object?> get props => [filter];
}

final class SearchProjectsChanged extends ProjectsEvent {
  const SearchProjectsChanged(this.query);
  final String query;

  @override
  List<Object?> get props => [query];
}

class ProjectsState extends Equatable {
  const ProjectsState({
    this.projects = const [],
    this.galleryVideos = const [],
    this.filter = ProjectFilter.all,
    this.searchQuery = '',
    this.isLoading = false,
  });

  final List<CaptionProject> projects;
  final List<MediaVideoItem> galleryVideos;
  final ProjectFilter filter;
  final String searchQuery;
  final bool isLoading;

  List<CaptionProject> get filteredProjects {
    return projects.where((project) {
      final matchesFilter = switch (filter) {
        ProjectFilter.all => true,
        ProjectFilter.reels => project.isPortrait,
        ProjectFilter.hindi =>
          project.languageCode == 'hi' || project.languageCode == 'mr',
        ProjectFilter.english => project.languageCode == 'en',
      };
      if (!matchesFilter) return false;
      if (searchQuery.trim().isEmpty) return true;
      return project.title.toLowerCase().contains(
        searchQuery.trim().toLowerCase(),
      );
    }).toList();
  }

  ProjectsState copyWith({
    List<CaptionProject>? projects,
    List<MediaVideoItem>? galleryVideos,
    ProjectFilter? filter,
    String? searchQuery,
    bool? isLoading,
  }) {
    return ProjectsState(
      projects: projects ?? this.projects,
      galleryVideos: galleryVideos ?? this.galleryVideos,
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  List<Object?> get props => [
    projects,
    galleryVideos,
    filter,
    searchQuery,
    isLoading,
  ];
}

class ProjectsBloc extends Bloc<ProjectsEvent, ProjectsState> {
  ProjectsBloc({required this._repository})
    : super(const ProjectsState(isLoading: true)) {
    on<LoadProjectsRequested>(_onLoad);
    on<SaveProjectRequested>(_onSave);
    on<DeleteProjectRequested>(_onDelete);
    on<FilterProjectsChanged>(_onFilterChanged);
    on<SearchProjectsChanged>(_onSearchChanged);
  }

  final ProjectRepository _repository;

  Future<void> _onLoad(
    LoadProjectsRequested event,
    Emitter<ProjectsState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    final projects = await _repository.getRecentProjects();
    final videos = await _repository.getGalleryVideos();
    emit(
      state.copyWith(
        projects: projects,
        galleryVideos: videos,
        isLoading: false,
      ),
    );
  }

  Future<void> _onSave(
    SaveProjectRequested event,
    Emitter<ProjectsState> emit,
  ) async {
    await _repository.saveProject(event.project);
    final projects = await _repository.getRecentProjects();
    emit(state.copyWith(projects: projects));
  }

  Future<void> _onDelete(
    DeleteProjectRequested event,
    Emitter<ProjectsState> emit,
  ) async {
    await _repository.deleteProject(event.projectId);
    final projects = await _repository.getRecentProjects();
    emit(state.copyWith(projects: projects));
  }

  void _onFilterChanged(
    FilterProjectsChanged event,
    Emitter<ProjectsState> emit,
  ) {
    emit(state.copyWith(filter: event.filter));
  }

  void _onSearchChanged(
    SearchProjectsChanged event,
    Emitter<ProjectsState> emit,
  ) {
    emit(state.copyWith(searchQuery: event.query));
  }
}
