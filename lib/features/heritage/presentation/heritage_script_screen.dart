import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_guide_section.dart';
import 'package:chaerok/shared/widgets/chaerok_appbar.dart';
import 'package:flutter/material.dart';

/// 「해설 글로 읽기」 화면 (Figma F-05). Odii 해설 대본을 문단 단위로 보여 준다.
/// 대본에는 재생 위치 정보가 없어 오디오와 문장을 맞춰 강조하지 않는다.
class HeritageScriptScreen extends StatelessWidget {
  const HeritageScriptScreen({super.key, required this.args});

  final HeritageScriptArgs args;

  @override
  Widget build(BuildContext context) {
    final paragraphs = args.script
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: ChaerokColors.background,
      appBar: const ChaerokAppbar(title: '해설 글로 읽기'),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            ChaerokSpacing.xl,
            ChaerokSpacing.xs,
            ChaerokSpacing.xl,
            ChaerokSpacing.xxl,
          ),
          children: [
            Text(args.title, style: ChaerokTypography.titleMedium),
            const SizedBox(height: ChaerokSpacing.xxs),
            Text(
              args.subtitle,
              style: ChaerokTypography.caption.copyWith(
                color: ChaerokColors.textSecondary,
              ),
            ),
            const SizedBox(height: ChaerokSpacing.lg),
            for (final (i, paragraph) in paragraphs.indexed) ...[
              if (i > 0) const SizedBox(height: ChaerokSpacing.md),
              Text(paragraph, style: ChaerokTypography.bodyLarge),
            ],
          ],
        ),
      ),
    );
  }
}
