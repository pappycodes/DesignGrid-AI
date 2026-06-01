import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'projects_event.dart';
import 'projects_state.dart';
import '../../data/models/project.dart';

class ProjectsBloc extends Bloc<ProjectsEvent, ProjectsState> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  ProjectsBloc() : super(const ProjectsState()) {
    on<LoadProjectsEvent>((event, emit) async {
      final user = _auth.currentUser;
      if (user == null) {
        emit(const ProjectsState(projects: [], saved: [], drafts: []));
        return;
      }

      emit(state.copyWith(isLoading: true, errorMessage: null));
      
      try {
        final snapshot = await _firestore
            .collection('projects')
            .where('user_id', isEqualTo: user.uid)
            .orderBy('created_at', descending: true)
            .get();

        final projects = snapshot.docs.map((doc) {
          final data = doc.data();
          return Project(
            id: doc.id,
            title: data['title'] ?? 'Untitled',
            type: data['type'] ?? 'Custom',
            previewUrl: data['preview_url'] ?? '',
            createdAt: (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
          );
        }).toList();
        
        emit(state.copyWith(
          projects: projects,
          saved: projects.take(1).toList(), 
          drafts: projects.skip(1).toList(),
          isLoading: false,
        ));
      } catch (e) {
        emit(state.copyWith(
          isLoading: false, 
          errorMessage: 'Failed to load projects. Definition: Cloud sync error. Fix: Check your internet connection.'
        ));
      }
    });

    on<SearchProjectsEvent>((event, emit) {
      if (event.query.isEmpty) {
        add(LoadProjectsEvent());
        return;
      }

      final filtered = state.projects.where((p) {
        return p.title.toLowerCase().contains(event.query.toLowerCase());
      }).toList();

      emit(state.copyWith(
        projects: filtered,
      ));
    });

    on<DeleteProjectEvent>((event, emit) async {
      emit(state.copyWith(errorMessage: null));
      try {
        await _firestore.collection('projects').doc(event.projectId).delete();
        add(LoadProjectsEvent()); 
      } catch (e) {
        emit(state.copyWith(
          errorMessage: 'Failed to delete project. Definition: Database write restricted. Fix: Ensure you are logged in and have permissions.'
        ));
      }
    });

    on<SaveProjectEvent>((event, emit) async {
      final user = _auth.currentUser;
      if (user == null) {
        emit(state.copyWith(errorMessage: 'Authentication required. Definition: User not logged in. Fix: Please sign in to save designs.'));
        return;
      }

      emit(state.copyWith(isLoading: true, errorMessage: null));

      try {
        await _firestore.collection('projects').add({
          'user_id': user.uid,
          'title': event.title,
          'type': event.type,
          'layers': event.layers,
          'preview_url': '', 
          'created_at': FieldValue.serverTimestamp(),
        });
        add(LoadProjectsEvent()); 
      } catch (e) {
        emit(state.copyWith(
          isLoading: false,
          errorMessage: 'Failed to save design. Definition: Firestore quota or offline error. Fix: Check your storage limits or network.'
        ));
      }
    });
  }
}
