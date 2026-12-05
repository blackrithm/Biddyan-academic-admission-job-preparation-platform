import 'package:flutter/material.dart';

import '../screens/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';

class AdminUserManagementScreen extends StatefulWidget {
  const AdminUserManagementScreen({super.key, this.service});

  final AdminUserService? service;

  @override
  State<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState
    extends State<AdminUserManagementScreen> {
  final _searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _users;
  String _role = 'student';

  AdminUserService get _service =>
      widget.service ?? AdminUserService(apiClient);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final future = _service.list(
      role: _role,
      search: _searchController.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _users = future;
    });
    await future;
  }

  Future<void> _editUser(Map<String, dynamic>? user) async {
    final isNew = user == null;
    final phoneController = TextEditingController(
      text: user?['phone_number']?.toString() ?? '',
    );
    final emailController = TextEditingController(
      text: user?['email']?.toString() ?? '',
    );
    final nameController = TextEditingController(
      text: user?['display_name']?.toString() ?? '',
    );
    final passwordController = TextEditingController();
    final institutionController = TextEditingController(
      text: user?['institution_name']?.toString() ?? '',
    );
    final locationController = TextEditingController(
      text: user?['location']?.toString() ?? '',
    );
    var role = user == null
        ? _role
        : (user['role'] == 'admin' ? 'admin' : 'student');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isNew ? 'নতুন ইউজার' : 'ইউজার এডিট'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'নাম'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'মোবাইল নম্বর'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'ইমেইল'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: role,
                    decoration: const InputDecoration(labelText: 'একাউন্ট টাইপ'),
                    items: const [
                      DropdownMenuItem(value: 'student', child: Text('স্টুডেন্ট')),
                      DropdownMenuItem(value: 'admin', child: Text('অ্যাডমিন')),
                    ],
                    onChanged: (value) {
                      if (value != null) setDialogState(() => role = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: isNew ? 'পাসওয়ার্ড' : 'নতুন পাসওয়ার্ড (ঐচ্ছিক)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: institutionController,
                    decoration: const InputDecoration(labelText: 'শিক্ষা প্রতিষ্ঠান'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: locationController,
                    decoration: const InputDecoration(labelText: 'লোকেশন'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('বন্ধ করুন'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(isNew ? 'তৈরি করুন' : 'সংরক্ষণ'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) return;
    if (phoneController.text.trim().isEmpty && emailController.text.trim().isEmpty) {
      _showMessage('মোবাইল নম্বর বা ইমেইল প্রয়োজন');
      return;
    }
    if (isNew && passwordController.text.length < 4) {
      _showMessage('পাসওয়ার্ড কমপক্ষে ৪ অক্ষর দিন');
      return;
    }

    try {
      final body = <String, dynamic>{
        'phoneNumber': phoneController.text.trim(),
        'email': emailController.text.trim(),
        'displayName': nameController.text.trim(),
        'role': role,
        'institutionName': institutionController.text.trim(),
        'location': locationController.text.trim(),
        if (passwordController.text.isNotEmpty)
          'password': passwordController.text,
      };
      if (isNew) {
        await _service.create(body);
      } else {
        await _service.update(user['id'].toString(), body);
      }
      await _load();
      _showMessage(isNew ? 'ইউজার তৈরি হয়েছে' : 'ইউজার আপডেট হয়েছে');
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ইউজার ডিলিট করবেন?'),
        content: Text('${user['display_name'] ?? 'এই ইউজার'}-কে ডিলিট করা হবে।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('না'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ডিলিট'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.remove(user['id'].toString());
      await _load();
      _showMessage('ইউজার ডিলিট হয়েছে');
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  List<Map<String, dynamic>> _batches(Map<String, dynamic> user) {
    final value = user['batches'];
    if (value is! List) return const [];
    return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  List<Map<String, dynamic>> _exams(Map<String, dynamic> user) {
    final value = user['exams'];
    if (value is! List) return const [];
    return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('ইউজার ম্যানেজমেন্ট'),
        actions: [
          IconButton(
            tooltip: 'রিফ্রেশ',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'নতুন ইউজার',
            onPressed: () => _editUser(null),
            icon: const Icon(Icons.person_add_alt_1_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'student', label: Text('স্টুডেন্ট')),
                    ButtonSegment(value: 'admin', label: Text('অ্যাডমিন')),
                  ],
                  selected: {_role},
                  onSelectionChanged: (selection) {
                    setState(() => _role = selection.first);
                    _load();
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchController,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                    labelText: 'নাম, মোবাইল বা ইমেইল দিয়ে খুঁজুন',
                    suffixIcon: IconButton(
                      tooltip: 'খুঁজুন',
                      onPressed: _load,
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _users,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text(snapshot.error.toString()));
                }
                final users = snapshot.data ?? const [];
                if (users.isEmpty) {
                  return const Center(child: Text('কোনো ইউজার পাওয়া যায়নি'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final batches = _batches(user);
                    final exams = _exams(user);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ExpansionTile(
                        leading: CircleAvatar(
                          child: Text(
                            (user['display_name']?.toString().trim().isNotEmpty == true)
                                ? user['display_name'].toString().trim()[0]
                                : '?',
                          ),
                        ),
                        title: Text(user['display_name']?.toString() ?? 'Biddyan User'),
                        subtitle: Text([
                          user['phone_number']?.toString(),
                          user['email']?.toString(),
                        ].whereType<String>().where((value) => value.isNotEmpty).join(' • ')),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'এডিট',
                              onPressed: () => _editUser(user),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'ডিলিট',
                              onPressed: () => _deleteUser(user),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        children: [
                          if (user['institution_name']?.toString().isNotEmpty == true)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.school_outlined),
                              title: Text(user['institution_name'].toString()),
                            ),
                          if (user['location']?.toString().isNotEmpty == true)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.location_on_outlined),
                              title: Text(user['location'].toString()),
                            ),
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.assignment_outlined),
                            title: Text('দেয়া পরীক্ষা: ${user['exam_count'] ?? exams.length}টি'),
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final batch in batches)
                                Chip(label: Text(batch['name']?.toString() ?? 'ব্যাচ')),
                            ],
                          ),
                          if (batches.isEmpty)
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text('কোনো exam batch enrollment নেই'),
                            ),
                          const Divider(),
                          for (final exam in exams)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.fact_check_outlined),
                              title: Text(exam['exam_title']?.toString() ?? 'পরীক্ষা'),
                              subtitle: Text(
                                'Score: ${exam['score'] ?? '—'} • সঠিক: ${exam['correct_count'] ?? '—'} • ভুল: ${exam['wrong_count'] ?? '—'}',
                              ),
                            ),
                          if (exams.isEmpty)
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text('এখনও কোনো পরীক্ষা দেয়নি'),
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
