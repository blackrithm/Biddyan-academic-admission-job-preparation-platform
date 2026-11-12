import 'package:flutter/material.dart';

import '../providers/providers.dart';
import '../services/bookmark_service.dart';

class BookmarkButton extends StatefulWidget {
  const BookmarkButton({
    super.key,
    required this.itemType,
    required this.itemId,
    this.activeIcon = Icons.bookmark,
    this.inactiveIcon = Icons.bookmark_border,
    this.activeColor,
  });

  final String itemType;
  final String itemId;
  final IconData activeIcon;
  final IconData inactiveIcon;
  final Color? activeColor;

  @override
  State<BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends State<BookmarkButton> {
  bool _bookmarked = false;

  @override
  void initState() {
    super.initState();
    _loadBookmark();
  }

  @override
  void didUpdateWidget(covariant BookmarkButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemType != widget.itemType ||
        oldWidget.itemId != widget.itemId) {
      _loadBookmark();
    }
  }

  Future<void> _loadBookmark() async {
    try {
      final ids = await BookmarkService(apiClient).list(widget.itemType);
      if (mounted) setState(() => _bookmarked = ids.contains(widget.itemId));
    } catch (_) {}
  }

  Future<void> _toggle() async {
    final previous = _bookmarked;
    final next = !previous;
    setState(() => _bookmarked = next);
    try {
      await BookmarkService(apiClient)
          .set(widget.itemType, widget.itemId, next);
    } catch (error) {
      if (!mounted) return;
      setState(() => _bookmarked = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('বুকমার্ক সংরক্ষণ হয়নি: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: _bookmarked ? 'বুকমার্ক সরান' : 'বুকমার্ক করুন',
        visualDensity: VisualDensity.compact,
        onPressed: _toggle,
        icon: Icon(
          _bookmarked ? widget.activeIcon : widget.inactiveIcon,
          color: _bookmarked
              ? widget.activeColor ?? Theme.of(context).colorScheme.primary
              : null,
        ),
      );
}
