import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';  // 👈 ADD THIS


import '../app_constants.dart';

class FirestoreDealsPage extends StatefulWidget {
  final String initialCategory;

  const FirestoreDealsPage({
    super.key,
    this.initialCategory = 'All',
  });

  @override
  FirestoreDealsPageState createState() => FirestoreDealsPageState();
}

class FirestoreDealsPageState extends State<FirestoreDealsPage> {
  String _searchQuery = '';
  String _categoryFilter = 'All';
  SortMode _sortMode = SortMode.newest;

  // 👇 keep track of which deals this user has liked (by deal document ID)
  Set<String> _likedDealIds = {};

  List<String> get _chipCategories => ['All', ...kDealCategories];

  @override
  void initState() {
    super.initState();
    _categoryFilter = widget.initialCategory;
    _loadLikedDeals();  // 👈 load liked IDs from local storage
  }

  Future<void> _loadLikedDeals() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList('likedDeals') ?? [];
    setState(() {
      _likedDealIds = stored.toSet();
    });
  }

  Future<void> _toggleLike(
    DocumentReference docRef,
    bool currentlyLiked,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    setState(() {
      if (currentlyLiked) {
        _likedDealIds.remove(docRef.id);
      } else {
        _likedDealIds.add(docRef.id);
      }
    });

    // persist locally
    await prefs.setStringList('likedDeals', _likedDealIds.toList());

    // update Firestore count
    await docRef.update({
      'likes': FieldValue.increment(currentlyLiked ? -1 : 1),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryGreen,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'All Deals',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          // Search
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search for a business or deal type...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => setState(() {
                _searchQuery = value.toLowerCase();
              }),
            ),
          ),

          // Category chips
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemBuilder: (context, i) {
                final cat = _chipCategories[i];
                final selected = _categoryFilter == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) => setState(() => _categoryFilter = cat),
                );
              },
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemCount: _chipCategories.length,
            ),
          ),

          // Sort dropdown
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(
              children: [
                const Text(
                  'Sort by:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 10),
                DropdownButton<SortMode>(
                  value: _sortMode,
                  items: const [
                    DropdownMenuItem(
                      value: SortMode.newest,
                      child: Text('Newest'),
                    ),
                    DropdownMenuItem(
                      value: SortMode.oldest,
                      child: Text('Oldest'),
                    ),
                    DropdownMenuItem(
                      value: SortMode.popular,
                      child: Text('Most Popular'),
                    ),
                  ],
                  onChanged: (m) {
                    if (m == null) return;
                    setState(() => _sortMode = m);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Live list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('deals')
                  .orderBy('approvedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('No deals yet 👀'));
                }

                final docs = snapshot.data!.docs;

                // Filter by search + category
                final filtered = docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final business =
                      (data['business'] ?? '').toString().toLowerCase();
                  final description =
                      (data['description'] ?? '').toString().toLowerCase();
                  final category =
                      (data['category'] ?? 'Other').toString();

                  final matchSearch = _searchQuery.isEmpty
                      ? true
                      : (business.contains(_searchQuery) ||
                          description.contains(_searchQuery));

                  final matchCategory =
                      (_categoryFilter == 'All') || (category == _categoryFilter);

                  return matchSearch && matchCategory;
                }).toList();

                // Sort locally
                filtered.sort((a, b) {
                  final da = a.data() as Map<String, dynamic>;
                  final db = b.data() as Map<String, dynamic>;

                  final ta = (da['approvedAt'] as Timestamp?)
                          ?.toDate() ??
                      DateTime.fromMillisecondsSinceEpoch(0);
                  final tb = (db['approvedAt'] as Timestamp?)
                          ?.toDate() ??
                      DateTime.fromMillisecondsSinceEpoch(0);

                  final la = (da['likes'] ?? 0) as int;
                  final lb = (db['likes'] ?? 0) as int;

                  switch (_sortMode) {
                    case SortMode.newest:
                      return tb.compareTo(ta);
                    case SortMode.oldest:
                      return ta.compareTo(tb);
                    case SortMode.popular:
                      return lb.compareTo(la);
                  }
                });

                if (filtered.isEmpty) {
                  return const Center(child: Text('No matches found.'));
                }

                return ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final doc = filtered[i];
                    final data = doc.data() as Map<String, dynamic>;
                    final business = data['business'] ?? 'Unknown Business';
                    final description = data['description'] ?? 'No description';
                    final category = data['category'] ?? 'Other';
                    final timestamp = (data['approvedAt'] as Timestamp?)?.toDate();
                    final imageUrl = data['imageUrl'] ?? '';
                    final likes = (data['likes'] ?? 0) as int;
                    final isLiked = _likedDealIds.contains(doc.id);

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (imageUrl.isNotEmpty)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                imageUrl,
                                height: 160,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ListTile(
                            title: Text(
                              business,
                              style: const TextStyle(fontWeight: FontWeight.bold),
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

                                    // 👇 DATE GOES HERE — small & grey
                                    if (timestamp != null)
                                      Text(
                                        '${timestamp.month}/${timestamp.day}/${timestamp.year}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),

                                    Spacer(),

                                    // ❤️ LIKE BUTTON
                                    IconButton(
                                      icon: Icon(
                                        isLiked ? Icons.favorite : Icons.favorite_border,
                                        color: isLiked ? Colors.red : Colors.grey,
                                        size: 20,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () {
                                        _toggleLike(doc.reference, isLiked);
                                      },
                                    ),

                                    // 👍 LIKE COUNT
                                    Text(
                                      '$likes',
                                      style: const TextStyle(fontSize: 12),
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
          ),
        ],
      ),
    );
  }
}
