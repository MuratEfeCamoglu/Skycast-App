import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/provinces.dart';
import '../theme/app_theme.dart';

/// Bugün ekranının üstündeki il düğmesi: seçili il adı + aşağı ok.
/// Dokununca 81 ilin aranabilir listesi açılır.
class ProvincePickerButton extends StatelessWidget {
  const ProvincePickerButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  /// Düğmede yazan ad (ilçe seçiliyse "Kadıköy, İstanbul").
  final String label;
  final Province? selected;
  final ValueChanged<Province> onSelected;

  Future<void> _open(BuildContext context) async {
    final province = await showModalBottomSheet<Province>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _ProvinceSheet(selected: selected),
    );
    if (province != null) onSelected(province);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'İl seç, şu an $label',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => _open(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                LucideIcons.mapPin,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                LucideIcons.chevronDown,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProvinceSheet extends StatefulWidget {
  const _ProvinceSheet({required this.selected});

  final Province? selected;

  @override
  State<_ProvinceSheet> createState() => _ProvinceSheetState();
}

class _ProvinceSheetState extends State<_ProvinceSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = normalizeTr(_query);
    final list = [...provinces]..sort((a, b) => trCompare(a.name, b.name));
    final shown = q.isEmpty
        ? list
        : list
              .where(
                (p) =>
                    normalizeTr(p.name).contains(q) ||
                    p.plateCode.startsWith(_query.trim()),
              )
              .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 5,
            decoration: BoxDecoration(
              color: AppColors.separator,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text('İl Seç', style: AppText.sectionTitle),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kapat'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: CupertinoSearchTextField(
              placeholder: 'İl adı veya plaka',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? const Center(
                    child: Text('Eşleşen il yok', style: AppText.caption),
                  )
                : ListView.builder(
                    controller: scroll,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      4,
                      16,
                      MediaQuery.paddingOf(context).bottom + 16,
                    ),
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final p = shown[i];
                      final isSelected = p.plate == widget.selected?.plate;
                      return _GroupedRow(
                        first: i == 0,
                        last: i == shown.length - 1,
                        onTap: () => Navigator.pop(context, p),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 32,
                              child: Text(
                                p.plateCode,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                p.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  color: AppColors.textPrimary,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                LucideIcons.check,
                                size: 18,
                                color: AppColors.primary,
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// iOS "inset grouped" liste hücresi: ilk/son hücrede yuvarlak köşe, arada ince ayraç.
class _GroupedRow extends StatelessWidget {
  const _GroupedRow({
    required this.first,
    required this.last,
    required this.onTap,
    required this.child,
  });

  final bool first;
  final bool last;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(AppRadius.md);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.vertical(
        top: first ? r : Radius.zero,
        bottom: last ? r : Radius.zero,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            border: last
                ? null
                : const Border(
                    bottom: BorderSide(color: AppColors.separator, width: 0.5),
                  ),
          ),
          child: child,
        ),
      ),
    );
  }
}
