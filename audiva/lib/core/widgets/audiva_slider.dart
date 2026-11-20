import 'package:flutter/material.dart';
import '../theme/audiva_theme.dart';

/// Compact, interactive slider styled like Audiva's web player seek bar.
class AudivaSlider extends StatelessWidget {
  const AudivaSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.palette,
    this.compact = false,
    this.label = 'Progression',
    this.formatValue,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final AudivaPalette palette;
  final bool compact;
  final String label;
  final String Function(double value)? formatValue;

  @override
  Widget build(BuildContext context) {
    final accent = palette.apple ? palette.accent : const Color(0xff76eee9);
    final inactive = palette.apple
        ? palette.text.withValues(alpha: .16)
        : Colors.white.withValues(alpha: .14);
    return Semantics(
      slider: true,
      label: label,
      value: '${(value.clamp(0.0, 1.0) * 100).round()}%',
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: compact ? 3 : 4,
          activeTrackColor: accent,
          inactiveTrackColor: inactive,
          secondaryActiveTrackColor: accent,
          thumbColor: accent,
          overlayColor: accent.withValues(alpha: .18),
          overlayShape: RoundSliderOverlayShape(
            overlayRadius: compact ? 12 : 15,
          ),
          thumbShape: RoundSliderThumbShape(
            enabledThumbRadius: compact ? 4 : 5,
            elevation: 0,
            pressedElevation: 1,
          ),
          trackShape: const RoundedRectSliderTrackShape(),
          valueIndicatorColor: accent,
          valueIndicatorTextStyle: TextStyle(
            color: palette.apple ? Colors.white : palette.background,
          ),
          showValueIndicator: ShowValueIndicator.onlyForContinuous,
        ),
        child: Slider(
          value: value.isFinite ? value.clamp(0.0, 1.0) : 0,
          min: 0,
          max: 1,
          onChanged: onChanged,
          label: formatValue?.call(value.clamp(0.0, 1.0)),
          semanticFormatterCallback: (v) => '${(v * 100).round()}%',
        ),
      ),
    );
  }
}
