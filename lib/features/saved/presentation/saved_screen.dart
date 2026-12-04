import 'package:flutter/material.dart';

import '../../../core/widgets/tab_app_bar.dart';
import '../../bookmarks/presentation/bookmarks_screen.dart';
import '../../quotes/presentation/quotes_list.dart';
import '../../vocabulary/presentation/vocabulary_list.dart';

/// Saved tab: what the user kept while reading, in sections (UI/UX §7.7).
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: tabAppBar(
          context,
          title: 'Saved',
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Bookmarks'),
              Tab(text: 'Quotes'),
              Tab(text: 'Vocabulary'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [BookmarksList(), QuotesList(), VocabularyList()],
        ),
      ),
    );
  }
}
