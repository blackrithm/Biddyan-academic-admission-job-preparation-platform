import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../providers/providers.dart';
import '../services/course_service.dart';

class CourseHomeSection extends StatefulWidget {
  const CourseHomeSection({super.key});

  @override
  State<CourseHomeSection> createState() => _CourseHomeSectionState();
}

class _CourseHomeSectionState extends State<CourseHomeSection> {
  late Future<List<Map<String, dynamic>>> _courses;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _courses = CourseService(apiClient).list();

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'ভিডিও কোর্স',
                  style: TextStyle(
                    color: AppConstants.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => context.push('/courses'),
                icon: const Icon(Icons.arrow_forward, size: 17),
                label: const Text('সব কোর্স'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _courses,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2F0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('কোর্স লোড হচ্ছে...'),
                    ],
                  ),
                );
              }

              if (snapshot.hasError) {
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3EF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF0D6CD)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off_outlined,
                          color: AppConstants.accent),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('কোর্স লোড করা যায়নি।')),
                      TextButton.icon(
                        onPressed: () => setState(_load),
                        icon: const Icon(Icons.refresh, size: 17),
                        label: const Text('আবার চেষ্টা করুন'),
                      ),
                    ],
                  ),
                );
              }

              final courses = (snapshot.data ?? const <Map<String, dynamic>>[])
                  .take(4)
                  .toList();

              if (courses.isEmpty) {
                return InkWell(
                  onTap: () => context.push('/courses'),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppConstants.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFDCE7E3)),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFFE4F0EC),
                          child: Icon(Icons.ondemand_video_outlined,
                              color: AppConstants.primary),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'আপনার পছন্দের কোর্স খুঁজুন',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const Icon(Icons.chevron_right,
                            color: AppConstants.primary),
                      ],
                    ),
                  ),
                );
              }

              return Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppConstants.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDCE7E3)),
                ),
                child: Column(
                  children: [
                    for (var index = 0; index < courses.length; index++)
                      InkWell(
                        onTap: () => context.push('/courses/${courses[index]['id']}'),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: index.isEven
                                ? const Color(0xFFF3F8F7)
                                : const Color(0xFFEAF4F7),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.play_circle_outline,
                                  color: AppConstants.primary,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      courses[index]['title']?.toString() ??
                                          'ভিডিও কোর্স',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      courses[index]['subtitle']?.toString() ??
                                          'ভিডিও লেসন, নোট ও মডিউল',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppConstants.mutedText,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right,
                                  color: AppConstants.primary, size: 18),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      );
}
