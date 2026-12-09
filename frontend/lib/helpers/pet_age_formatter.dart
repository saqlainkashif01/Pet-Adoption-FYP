import 'package:petadoption/models/response_models/pet_response.dart';

enum PetAgeUnit {
  months,
  years,
  yearsAndMonths,
}

class ParsedPetAge {
  final int totalMonths;
  final double decimalYears;
  final String display;

  const ParsedPetAge({
    required this.totalMonths,
    required this.decimalYears,
    required this.display,
  });
}

class PetAgeFormatter {
  static const String validationErrorMessage =
      'Enter a valid age (e.g., 5 months, 0.5, 2 years, or 1 yr 6 mos)';
  static const int maxAgeMonths = 100 * 12;

  static final RegExp _compoundRegex = RegExp(
    r'^\s*(\d+(?:\.\d+)?)\s*(?:years?|yrs?|y)\s*,?\s*(\d+)\s*(?:months?|mos?|m)\s*$',
    caseSensitive: false,
  );
  static final RegExp _monthsOnlyRegex = RegExp(
    r'^\s*(\d+(?:\.\d+)?)\s*(?:months?|mos?|m)\s*$',
    caseSensitive: false,
  );
  static final RegExp _yearsOnlyExplicitRegex = RegExp(
    r'^\s*(\d+(?:\.\d+)?)\s*(?:years?|yrs?|y)\s*$',
    caseSensitive: false,
  );
  static final RegExp _plainNumberRegex = RegExp(
    r'^\s*(\d+(?:\.\d+)?)\s*$',
  );

  /// Formats an integer month count into a human-readable pet age string.
  static String formatMonths(int totalMonths) {
    if (totalMonths <= 0) {
      return '< 1 year';
    }
    if (totalMonths < 12) {
      return totalMonths == 1 ? '1 month' : '$totalMonths months';
    }
    final years = totalMonths ~/ 12;
    final months = totalMonths % 12;
    if (months == 0) {
      return years == 1 ? '1 year' : '$years years';
    }
    final shortYear = years == 1 ? '1 yr' : '$years yrs';
    final shortMonth = months == 1 ? '1 mo' : '$months mos';
    return '$shortYear $shortMonth';
  }

  /// Parses flexible age input into totalMonths, decimalYears, and display string.
  /// Returns null if the input is invalid, zero, negative, or exceeds 100 years.
  static ParsedPetAge? parse(
    String input, {
    PetAgeUnit defaultUnit = PetAgeUnit.years,
  }) {
    final text = input.trim();
    if (text.isEmpty) return null;

    int? totalMonths;

    final compoundMatch = _compoundRegex.firstMatch(text);
    if (compoundMatch != null) {
      final years = double.tryParse(compoundMatch.group(1)!);
      final months = int.tryParse(compoundMatch.group(2)!);
      if (years != null && months != null && years >= 0 && months >= 0) {
        totalMonths = (years * 12).round() + months;
      }
    }

    if (totalMonths == null) {
      final monthsMatch = _monthsOnlyRegex.firstMatch(text);
      if (monthsMatch != null) {
        final months = double.tryParse(monthsMatch.group(1)!);
        if (months != null) {
          totalMonths = months.round();
        }
      }
    }

    if (totalMonths == null) {
      final yearsMatch = _yearsOnlyExplicitRegex.firstMatch(text);
      if (yearsMatch != null) {
        final years = double.tryParse(yearsMatch.group(1)!);
        if (years != null) {
          totalMonths = (years * 12).round();
        }
      }
    }

    if (totalMonths == null) {
      final plainMatch = _plainNumberRegex.firstMatch(text);
      if (plainMatch != null) {
        final rawNum = plainMatch.group(1)!;
        final value = double.tryParse(rawNum);
        if (value != null) {
          if (defaultUnit == PetAgeUnit.months && !rawNum.contains('.')) {
            totalMonths = value.round();
          } else {
            totalMonths = (value * 12).round();
          }
        }
      }
    }

    if (totalMonths == null || totalMonths <= 0 || totalMonths > maxAgeMonths) {
      return null;
    }

    final decimalYears = ((totalMonths / 12.0) * 100).round() / 100.0;
    return ParsedPetAge(
      totalMonths: totalMonths,
      decimalYears: decimalYears,
      display: formatMonths(totalMonths),
    );
  }

  /// Validates an age input field. Returns null when valid, or an error string.
  static String? validate(
    String? input, {
    PetAgeUnit defaultUnit = PetAgeUnit.years,
  }) {
    if (input == null || input.trim().isEmpty) {
      return validationErrorMessage;
    }
    if (parse(input, defaultUnit: defaultUnit) == null) {
      return validationErrorMessage;
    }
    return null;
  }

  /// Formats a PetResponse's age cleanly for cards and detail views.
  static String format(
    PetResponse pet, {
    String fallback = 'Age N/A',
  }) {
    return formatValue(
      pet.age,
      ageDisplay: pet.ageDisplay,
      fallback: fallback,
    );
  }

  /// Formats raw age + optional ageDisplay from JSON or models.
  static String formatValue(
    dynamic rawAge, {
    String? ageDisplay,
    String fallback = 'Age N/A',
  }) {
    final trimmedDisplay = ageDisplay?.trim() ?? '';
    if (trimmedDisplay.isNotEmpty) {
      final parsed = parse(trimmedDisplay);
      return parsed?.display ?? trimmedDisplay;
    }

    if (rawAge == null) return fallback;
    if (rawAge is num) {
      if (!rawAge.isFinite) return fallback;
      if (rawAge <= 0) return '< 1 year';
      return formatMonths((rawAge * 12).round());
    }

    final str = rawAge.toString().trim();
    if (str.isEmpty) return fallback;

    final asNum = double.tryParse(str);
    if (asNum != null) {
      if (!asNum.isFinite) return fallback;
      if (asNum <= 0) return '< 1 year';
      return formatMonths((asNum * 12).round());
    }

    final parsed = parse(str);
    return parsed?.display ?? str;
  }

  /// Returns an editable initial text value for edit forms.
  static String initialInputText(
    dynamic rawAge, {
    String? ageDisplay,
  }) {
    final trimmedDisplay = ageDisplay?.trim() ?? '';
    if (trimmedDisplay.isNotEmpty) {
      final parsed = parse(trimmedDisplay);
      return parsed?.display ?? trimmedDisplay;
    }
    if (rawAge == null) return '';
    if (rawAge is num) {
      if (!rawAge.isFinite || rawAge <= 0) return '';
      return formatMonths((rawAge * 12).round());
    }
    final str = rawAge.toString().trim();
    if (str.isEmpty) return '';
    final asNum = double.tryParse(str);
    if (asNum != null) {
      if (!asNum.isFinite || asNum <= 0) return '';
      return formatMonths((asNum * 12).round());
    }
    final parsed = parse(str);
    return parsed?.display ?? str;
  }

  /// Infers the most appropriate unit chip from an existing age string.
  static PetAgeUnit inferUnit(dynamic rawAge, {String? ageDisplay}) {
    final text = initialInputText(rawAge, ageDisplay: ageDisplay).toLowerCase();
    if (text.contains('yr') && text.contains('mo')) {
      return PetAgeUnit.yearsAndMonths;
    }
    if (text.contains('mo')) {
      return PetAgeUnit.months;
    }
    return PetAgeUnit.years;
  }
}
