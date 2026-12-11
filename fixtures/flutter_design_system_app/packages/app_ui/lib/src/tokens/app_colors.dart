import 'package:material_ui/material_ui.dart';

/// Brand colors, read with `Theme.of(context).extension<AppColors>()!`.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({required this.brand, required this.surface});

  static const light = AppColors(
    brand: Color(0xFF3D5AFE),
    surface: Color(0xFFF5F5F5),
  );

  final Color brand;
  final Color surface;

  @override
  AppColors copyWith({Color? brand, Color? surface}) =>
      AppColors(brand: brand ?? this.brand, surface: surface ?? this.surface);

  @override
  AppColors lerp(AppColors? other, double t) => other == null
      ? this
      : AppColors(
          brand: Color.lerp(brand, other.brand, t)!,
          surface: Color.lerp(surface, other.surface, t)!,
        );
}
