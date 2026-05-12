import 'package:flutter/material.dart';
import '../theme/theme.dart';

/// Returns a deterministic pastel colour for the given person name from
/// [AppColors.avatarPalette].
///
/// The same name always maps to the same colour.
Color colourForName(String name) =>
    AppColors.avatarPalette[name.hashCode.abs() % AppColors.avatarPalette.length];
