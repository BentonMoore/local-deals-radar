import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_constants.dart';

class FavoritesDealsPage extends StatefulWidget {
  const FavoritesDealsPage({super.key});

  @override
  State<FavoritesDealsPage> createState() => _FavoritesDealsPageState();
}

class _FavoritesDealsPageState extends State<FavoritesDealsPage> {
  Set<String> _likedDealIds = {};
  bool _isLoadingLikes = true;

  @override
  void initState() {
    super.initState();
    _loadLikedDeals();
  }

  Future<void> _loadLikedDeals() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList('likedDeals') ?? [];
    setState(() {
      _likedDealIds = stored.toSet();
      _isLoadingLikes = false;
    });
  }

  Future<void> _toggleLike(DocumentReference docRef, bool currentlyLiked) async {
    final prefs = await SharedPreferences.getInstance();

    setState(() {
      if (currentlyLiked) {
        _likedDealIds.remove(docRef.id);
      } else {
        _likedDealIds.add(docRef.id);
      }
    });

    await prefs.setStringList('likedDeals', _likedDealIds.toList());

    // update Firestore likes count
    await docRef.update({
      'likes': FieldValue.increment(currentlyLiked ? -1 : 1),
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingLikes) {
      return Scaffold(
        appBar: AppBar(title: Text('Liked Deals')),
        body: Center(child: CircularProgressIndicator()),
      );
    }

      return Scaffold(
      appBar: AppBar(title: const Text('Liked Deals')),
      body: _likedDealIds.isEmpty
          ? const Center(
              child: Text(
                'You haven’t liked any deals yet.',
                style: TextStyle(fontSize: 16),
              ),
            )
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('deals')
                  .orderBy('approvedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('No deals available.'));
                }

                final allDocs = snapshot.data!.docs;

                // only keep liked deals
                final likedDocs = allDocs
                    .where((doc) => _likedDealIds.contains(doc.id))
                    .toList();

                if (likedDocs.isEmpty) {
                  return const Center(
                    child: Text('None of your liked deals are available.'),
                  );
                }

                return ListView.builder(
                  itemCount: likedDocs.length,
                  itemBuilder: (context, i) {
                    final doc = likedDocs[i];
                    final data =
                        doc.data() as Map<String, dynamic>; // Firestore map

                    final business =
                        data['business'] ?? 'Unknown Business';
                    final description =
                        data['description'] ?? 'No description';
                    final category = data['category'] ?? 'Other';
                    final imageUrl = data['imageUrl'] ?? '';
                    final timestamp = (data['approvedAt'] as Timestamp?)
                            ?.toDate() ??
                        (data['timestamp'] as Timestamp?)
                            ?.toDate(); // fallback
                    final likes = (data['likes'] ?? 0) as int;
                    final isLiked = _likedDealIds.contains(doc.id);

                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (imageUrl.isNotEmpty)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                imageUrl,
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ListTile(
                            title: Text(
                              business,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(description),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Chip(label: Text(category)),
                                    const SizedBox(width: 8),
                                    if (timestamp != null)
                                      Text(
                                        '${timestamp.month}/${timestamp.day}/${timestamp.year}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    const Spacer(),
                                    IconButton(
                                      icon: Icon(
                                        isLiked
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        color: isLiked
                                            ? Colors.red
                                            : Colors.grey,
                                        size: 20,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints(),
                                      onPressed: () {
                                        _toggleLike(
                                            doc.reference, isLiked);
                                      },
                                    ),
                                    Text(
                                      '$likes',
                                      style:
                                          const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
