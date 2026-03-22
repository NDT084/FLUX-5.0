import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/group_provider.dart';
import '../services/supabase_auth_service.dart';
import '../models/study_group.dart';
import '../theme/app_theme.dart';

class AddGroupMembersScreen extends StatefulWidget {
  final StudyGroup group;

  const AddGroupMembersScreen({super.key, required this.group});

  @override
  State<AddGroupMembersScreen> createState() => _AddGroupMembersScreenState();
}

class _AddGroupMembersScreenState extends State<AddGroupMembersScreen> {
  final SupabaseAuthService _authService = SupabaseAuthService();
  List<Map<String, dynamic>> _allUsers = [];
  List<String> _currentMemberIds = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      final groupProvider = Provider.of<GroupProvider>(context, listen: false);

      // Charger tous les utilisateurs
      final users = await _authService.getAllUsers();
      _allUsers = List<Map<String, dynamic>>.from(users);

      // Charger les membres actuels
      await groupProvider.loadGroupMembers(widget.group.id);
      _currentMemberIds = groupProvider.currentGroupMembers
          .map((m) => m.userId)
          .toList();
    } catch (e) {
      debugPrint('Error loading data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _addMember(String userId, String username) async {
    final groupProvider = Provider.of<GroupProvider>(context, listen: false);

    final success = await groupProvider.joinGroup(widget.group.id, userId);

    if (mounted) {
      if (success) {
        setState(() {
          _currentMemberIds.add(userId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ $username a rejoint le groupe'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Erreur lors de l\'ajout'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.currentUser?.id;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(title: const Text('Ajouter des membres')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _allUsers.isEmpty
          ? const Center(child: Text('Aucun utilisateur disponible'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _allUsers.length,
              itemBuilder: (context, index) {
                final user = _allUsers[index];
                final userId = user['id'].toString();
                final username = user['username'].toString();
                final isCurrentUser = userId == currentUserId;
                final isMember = _currentMemberIds.contains(userId);

                if (isCurrentUser) return const SizedBox.shrink();

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.primaryColor,
                      child: Text(
                        username[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      username,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: isMember
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Membre',
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : ElevatedButton(
                            onPressed: () => _addMember(userId, username),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Ajouter'),
                          ),
                  ),
                );
              },
            ),
    );
  }
}
