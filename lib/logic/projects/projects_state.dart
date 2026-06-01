import 'package:equatable/equatable.dart';
import '../../data/models/project.dart';

class ProjectsState extends Equatable {
  final List<Project> projects;
  final List<Project> saved;
  final List<Project> drafts;
  final bool isLoading;
  final String? errorMessage;

  const ProjectsState({
    this.projects = const [],
    this.saved = const [],
    this.drafts = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  ProjectsState copyWith({
    List<Project>? projects,
    List<Project>? saved,
    List<Project>? drafts,
    bool? isLoading,
    String? errorMessage,
  }) {
    return ProjectsState(
      projects: projects ?? this.projects,
      saved: saved ?? this.saved,
      drafts: drafts ?? this.drafts,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [projects, saved, drafts, isLoading, errorMessage];
}
