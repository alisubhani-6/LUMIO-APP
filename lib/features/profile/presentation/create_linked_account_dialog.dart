import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../authentication/data/auth_repository.dart';

class CreateLinkedAccountDialog extends ConsumerStatefulWidget {
  final UserProfile creator;
  final bool
  creatingStudent; // true = Parent creates Child; false = Student creates Parent

  const CreateLinkedAccountDialog({
    super.key,
    required this.creator,
    required this.creatingStudent,
  });

  @override
  ConsumerState<CreateLinkedAccountDialog> createState() =>
      _CreateLinkedAccountDialogState();
}

class _CreateLinkedAccountDialogState
    extends ConsumerState<CreateLinkedAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _gradeCtrl = TextEditingController(text: 'Grade 9');
  final _curriculumCtrl = TextEditingController(text: 'IGCSE');
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _gradeCtrl.dispose();
    _curriculumCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final repo = ref.read(authRepositoryProvider);
      if (widget.creatingStudent) {
        await repo.createLinkedStudentFromParent(
          parentId: widget.creator.id,
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          phone: _phoneCtrl.text,
          password: _passwordCtrl.text,
          grade: _gradeCtrl.text,
          curriculum: _curriculumCtrl.text,
        );
      } else {
        await repo.createLinkedParentFromStudent(
          studentId: widget.creator.id,
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          phone: _phoneCtrl.text,
          password: _passwordCtrl.text,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.mintGreen,
            content: Text(
              widget.creatingStudent
                  ? 'Child account created & automatically linked!'
                  : 'Parent account created & automatically linked!',
              style: const TextStyle(color: AppColors.charcoal),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.creatingStudent
        ? 'Create & Link Child Account'
        : 'Create & Link Parent Account';

    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.creatingStudent
                      ? 'This student account will automatically link to your parent dashboard.'
                      : 'You can link one parent account to monitor your progress and hours.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email Address'),
                  validator: (v) => (v == null || !v.contains('@'))
                      ? 'Enter a valid email'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    hintText: '+14155552671',
                  ),
                  validator: (v) {
                    final phone = v?.replaceAll(RegExp(r'[\s()-]'), '');
                    if (phone == null ||
                        !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)) {
                      return 'Use international format, e.g. +14155552671';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Temporary Password',
                  ),
                  validator: (v) => (v == null || v.length < 6)
                      ? 'Minimum 6 characters'
                      : null,
                ),
                if (widget.creatingStudent) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _gradeCtrl,
                          decoration: const InputDecoration(labelText: 'Grade'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _curriculumCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Curriculum',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Create & Link'),
        ),
      ],
    );
  }
}
