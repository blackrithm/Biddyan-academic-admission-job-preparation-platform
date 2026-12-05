import 'package:flutter/material.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/topic_tree_picker.dart';

class AdminTopicVideosScreen extends StatefulWidget {
  const AdminTopicVideosScreen({super.key, this.videoService, this.topicService});

  final TopicVideoService? videoService;
  final TopicService? topicService;

  @override
  State<AdminTopicVideosScreen> createState() => _AdminTopicVideosScreenState();
}

class _AdminTopicVideosScreenState extends State<AdminTopicVideosScreen> {
  final _titleController = TextEditingController();
  final _urlController = TextEditingController();
  String? _topicId;
  String? _editingId;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  List<_VideoTopicOption> _topics = const [];
  List<TopicNode> _topicTree = const [];
  List<TopicVideo> _videos = const [];

  TopicVideoService get _videoService =>
      widget.videoService ?? TopicVideoService(apiClient);
  TopicService get _topicService => widget.topicService ?? TopicService(apiClient);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _flattenVideoTopics(List<TopicNode> nodes, [String? parentPath]) {
    for (final node in nodes) {
      final path = parentPath == null ? node.name : '$parentPath / ${node.name}';
      if (node.questionType == 'video') {
        _topics = [..._topics, _VideoTopicOption(id: node.id, label: path)];
      }
      _flattenVideoTopics(node.children, path);
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final roots = await _topicService.getTree();
      final videos = await _videoService.list(admin: true);
      _topicTree = roots;
      _topics = [];
      _flattenVideoTopics(roots);
      if (mounted) {
        setState(() {
          _videos = videos;
          if (_topicId == null && _topics.isNotEmpty) {
            _topicId = _topics.first.id;
          }
        });
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _validVideoUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 'youtu.be' ||
        host == 'youtube.com' ||
        host.endsWith('.youtube.com') ||
        host == 'youtube-nocookie.com' ||
        host.endsWith('.youtube-nocookie.com') ||
        host == 'fb.watch' ||
        host.endsWith('.fb.watch') ||
        host == 'facebook.com' ||
        host.endsWith('.facebook.com');
  }

  void _resetForm() {
    _editingId = null;
    _titleController.clear();
    _urlController.clear();
  }

  void _edit(TopicVideo video) {
    setState(() {
      _editingId = video.id;
      _topicId = video.topicId;
      _titleController.text = video.title;
      _urlController.text = video.videoUrl;
      _errorMessage = null;
    });
  }

  _VideoTopicOption? get _selectedTopic => _topics
      .where((topic) => topic.id == _topicId)
      .firstOrNull;

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final videoUrl = _urlController.text.trim();
    if (_topicId == null) {
      setState(() => _errorMessage = 'একটি Video topic বা subtopic নির্বাচন করুন।');
      return;
    }
    if (title.isEmpty) {
      setState(() => _errorMessage = 'ভিডিওর নাম লিখুন।');
      return;
    }
    if (!_validVideoUrl(videoUrl)) {
      setState(() => _errorMessage = 'HTTPS YouTube বা Facebook video link দিন।');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await _videoService.save(
        id: _editingId,
        topicId: _topicId!,
        title: title,
        videoUrl: videoUrl,
      );
      if (!mounted) return;
      setState(_resetForm);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('“$title” ভিডিও সংরক্ষণ হয়েছে।')),
      );
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _remove(TopicVideo video) async {
    try {
      await _videoService.remove(video.id);
      await _load();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('ভিডিও পরিচালনা'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Topic / Subtopic-এ YouTube বা Facebook video link যোগ করুন',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 12),
                              if (_topics.isEmpty)
                                const Text(
                                  'আগে Admin topic management-এ Video type topic/subtopic তৈরি করুন।',
                                )
                              else
                                InkWell(
                                  key: const ValueKey('admin-video-topic'),
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: _isSaving
                                      ? null
                                      : () async {
                                          final topicId =
                                              await showTopicTreePickerDialog(
                                            context: context,
                                            topics: _topicTree,
                                            selectedTopicId: _topicId,
                                            initialTypeFilter: 'video',
                                            selectableQuestionTypes:
                                                const {'video'},
                                          );
                                          if (topicId == null || !mounted) {
                                            return;
                                          }
                                          setState(() => _topicId = topicId);
                                        },
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Video topic / subtopic',
                                      prefixIcon: Icon(Icons.video_library_outlined),
                                      suffixIcon: Icon(Icons.search),
                                      border: OutlineInputBorder(),
                                    ),
                                    child: Text(
                                      _selectedTopic?.label ??
                                          'Video topic নির্বাচন করুন',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const ValueKey('admin-video-title'),
                                controller: _titleController,
                                decoration: const InputDecoration(
                                  labelText: 'ভিডিওর নাম',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const ValueKey('admin-video-url'),
                                controller: _urlController,
                                keyboardType: TextInputType.url,
                                decoration: const InputDecoration(
                                  labelText: 'YouTube / Facebook link',
                                  hintText: 'https://youtu.be/...',
                                  prefixIcon: Icon(Icons.link),
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              if (_errorMessage != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _errorMessage!,
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.error),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                children: [
                                  FilledButton.icon(
                                    key: const ValueKey('admin-video-save'),
                                    onPressed: _isSaving || _topics.isEmpty
                                        ? null
                                        : _save,
                                    icon: Icon(_isSaving
                                        ? Icons.hourglass_top
                                        : Icons.publish_outlined),
                                    label: Text(_editingId == null
                                        ? 'ভিডিও যোগ করুন'
                                        : 'আপডেট করুন'),
                                  ),
                                  if (_editingId != null)
                                    OutlinedButton.icon(
                                      onPressed: () => setState(_resetForm),
                                      icon: const Icon(Icons.close),
                                      label: const Text('Edit বাতিল'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('ভিডিও তালিকা (${_videos.length})',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (_videos.isEmpty)
                        const Text('এখনো কোনো video link যোগ করা হয়নি।')
                      else
                        for (final video in _videos)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.play_circle_outline),
                              title: Text(video.title),
                              subtitle: Text(
                                '${video.topicName}\n${video.videoUrl}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              isThreeLine: true,
                              trailing: Wrap(
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    onPressed: () => _edit(video),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'মুছুন',
                                    onPressed: () => _remove(video),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
      );
}

class _VideoTopicOption {
  const _VideoTopicOption({required this.id, required this.label});

  final String id;
  final String label;
}
