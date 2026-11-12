import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';

class AdminBookMakerScreen extends StatefulWidget {
  const AdminBookMakerScreen({super.key});

  @override
  State<AdminBookMakerScreen> createState() => _AdminBookMakerScreenState();
}

class _AdminBookMakerScreenState extends State<AdminBookMakerScreen> {
  late Future<List<BookSummary>> _books;

  @override
  void initState() {
    super.initState();
    _books = BookService(apiClient).listAdmin();
  }

  void _reload() {
    setState(() {
      _books = BookService(apiClient).listAdmin();
    });
  }

  Future<void> _delete(BookSummary book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('বই মুছে ফেলবেন?'),
        content: Text('“${book.title}” স্থায়ীভাবে মুছে যাবে।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('বাতিল'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('মুছুন'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await BookService(apiClient).remove(book.id);
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('বই মুছতে সমস্যা হয়েছে: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Book Maker'),
          leading: const BackButton(),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            await context.push('/admin/book-maker/new');
            if (mounted) _reload();
          },
          icon: const Icon(Icons.add),
          label: const Text('নতুন বই'),
        ),
        body: FutureBuilder<List<BookSummary>>(
          future: _books,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('বই লোড করা যায়নি: ${snapshot.error}'),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh),
                        label: const Text('আবার চেষ্টা করুন'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final books = snapshot.data ?? const <BookSummary>[];
            if (books.isEmpty) {
              return const Center(child: Text('এখনো কোনো বই তৈরি করা হয়নি।'));
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
              itemCount: books.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final book = books[index];
                return Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(switch (book.bookType) {
                        'slides' => Icons.slideshow_outlined,
                        'notes' => Icons.note_alt_outlined,
                        _ => Icons.menu_book_outlined,
                      }),
                    ),
                    title: Text(book.title),
                    subtitle: Text(
                      '${book.topicName}  •  ${_typeLabel(book.bookType)}  •  ${book.isPublished ? 'প্রকাশিত' : 'Draft'}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          context.push('/admin/book-maker/${book.id}').then((_) {
                            if (mounted) _reload();
                          });
                        } else if (value == 'delete') {
                          _delete(book);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('সম্পাদনা')),
                        PopupMenuItem(value: 'delete', child: Text('মুছুন')),
                      ],
                    ),
                    onTap: () => context.push('/admin/book-maker/${book.id}').then((_) {
                      if (mounted) _reload();
                    }),
                  ),
                );
              },
            );
          },
        ),
      );

  static String _typeLabel(String type) => switch (type) {
        'slides' => 'Slides',
        'notes' => 'Notes',
        _ => 'Book',
      };
}