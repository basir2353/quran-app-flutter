import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/culuma_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/culuma_provider.dart';

class QuranLearningCulumaSelectionScreen extends ConsumerStatefulWidget {
  const QuranLearningCulumaSelectionScreen({super.key});

  @override
  ConsumerState<QuranLearningCulumaSelectionScreen> createState() =>
      _QuranLearningCulumaSelectionScreenState();
}

class _QuranLearningCulumaSelectionScreenState
    extends ConsumerState<QuranLearningCulumaSelectionScreen> {
  final Set<String> _selectedIds = <String>{};
  bool _didSeedSelection = false;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final culumasAsync = ref.watch(culumasProvider(const CulumaFilter()));
    final selectedAsync = ref.watch(selectedCulumaIdsProvider);
    final primary = context.primaryColor;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        elevation: 0,
        title: const Text('Select Culumas'),
      ),
      body: selectedAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _buildCulumaList(culumasAsync, primary),
        data: (savedIds) {
          if (!_didSeedSelection) {
            _selectedIds
              ..clear()
              ..addAll(savedIds);
            _didSeedSelection = true;
          }
          return _buildCulumaList(culumasAsync, primary);
        },
      ),
    );
  }

  Widget _buildCulumaList(
    AsyncValue<List<CulumaModel>> culumasAsync,
    Color primary,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'After your entrance exam, choose the Culumas you want to focus on. '
            'Selected Culumas will appear in your Culuma section.',
            style: TextStyle(
              color: context.textSecondary,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ),
        Expanded(
          child: culumasAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 44),
                    const SizedBox(height: 10),
                    Text(
                      'Unable to load Culumas',
                      style: TextStyle(
                        color: context.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      e.toString(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            data: (culumas) {
              if (culumas.isEmpty) {
                return Center(
                  child: Text(
                    'No Culumas available right now.',
                    style: TextStyle(color: context.textSecondary),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                itemCount: culumas.length,
                itemBuilder: (context, index) {
                  final culuma = culumas[index];
                  final selected = _selectedIds.contains(culuma.id);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: CheckboxListTile(
                      value: selected,
                      activeColor: primary,
                      title: Text(
                        culuma.title,
                        style: TextStyle(
                          color: context.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: culuma.description.trim().isNotEmpty
                          ? Text(
                              culuma.description.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      onChanged: (value) {
                        setState(() {
                          if (value == true) {
                            _selectedIds.add(culuma.id);
                          } else {
                            _selectedIds.remove(culuma.id);
                          }
                        });
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveSelection,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                ),
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _selectedIds.isEmpty
                            ? 'Continue without selecting'
                            : 'Save and Continue',
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _saveSelection() async {
    setState(() => _saving = true);
    try {
      final storage = ref.read(selectedCulumaSelectionStorageProvider);
      await storage.saveSelectedCulumaIds(_selectedIds.toList());
      ref.invalidate(selectedCulumaIdsProvider);
      ref.invalidate(myCulumasProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _selectedIds.isEmpty
                ? 'No Culuma selected.'
                : '${_selectedIds.length} Culuma saved for your learning.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.go('/quran-learning/assessment-method');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
