import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:madebyhands/features/stories/domain/story.dart';
import 'package:madebyhands/features/stories/domain/story_repository.dart';

/// Stores entries in the `stories` collection and their pictures in Storage
/// under `stories/{id}/`.
class FirestoreStoryRepository implements StoryRepository {
  final FirebaseFirestore firestore;
  final FirebaseStorage storage;

  FirestoreStoryRepository({required this.firestore, required this.storage});

  CollectionReference<Map<String, dynamic>> get _stories =>
      firestore.collection('stories');

  List<Story> _toSortedList(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final stories = snapshot.docs.map((doc) {
      final data = doc.data();
      return Story.fromMap(
        doc.id,
        data,
        createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      );
    }).toList();
    // Sorted here so no composite index is needed on the server.
    stories.sort(Story.compare);
    return stories;
  }

  @override
  Stream<List<Story>> watchPublished() => _stories
      .where('isPublished', isEqualTo: true)
      .snapshots()
      .map(_toSortedList);

  @override
  Stream<List<Story>> watchAll() => _stories.snapshots().map(_toSortedList);

  @override
  Future<String> save(Story story, {Uint8List? imageBytes}) async {
    final isNew = story.id.isEmpty;
    final doc = isNew ? _stories.doc() : _stories.doc(story.id);

    var imageUrl = story.imageUrl;
    if (imageBytes != null) {
      final ref = storage.ref(
        'stories/${doc.id}/${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await ref.putData(
        imageBytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      imageUrl = await ref.getDownloadURL();
    }

    final data = story.copyWith(imageUrl: imageUrl).toMap();
    if (isNew) {
      await doc.set({
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await doc.update({...data, 'updatedAt': FieldValue.serverTimestamp()});
    }
    return doc.id;
  }

  @override
  Future<void> setPublished(String id, bool published) =>
      _stories.doc(id).update({
        'isPublished': published,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> delete(String id) async {
    await _stories.doc(id).delete();
    // Best effort: the entry is already gone, so a leftover picture must not
    // turn a successful delete into an error.
    try {
      final folder = await storage.ref('stories/$id').listAll();
      for (final item in folder.items) {
        await item.delete();
      }
    } catch (_) {}
  }
}
