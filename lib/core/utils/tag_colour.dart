import 'package:flutter/material.dart';
import '../theme/theme.dart';

/// Returns a deterministic colour for the given tag name from [AppColors.tagPalette].
///
/// The same tag name always maps to the same colour.
Color colourForTag(String tagName) =>
    AppColors.tagPalette[tagName.hashCode.abs() % AppColors.tagPalette.length];
