const AGE_VALIDATION_ERROR =
  'Enter a valid age (e.g., 5 months, 0.5, 2 years, or 1 yr 6 mos)';

const MAX_AGE_MONTHS = 100 * 12;

/**
 * Format an integer month count into a human-readable pet age string.
 * - < 12 months: "1 month" / "X months"
 * - Exact whole years: "1 year" / "X years"
 * - Mixed years & months: "1 yr 6 mos" / "2 yrs 3 mos"
 */
function formatMonths(totalMonths) {
  if (!Number.isFinite(totalMonths) || totalMonths <= 0) {
    return '< 1 year';
  }
  const rounded = Math.round(totalMonths);
  if (rounded < 12) {
    return rounded === 1 ? '1 month' : `${rounded} months`;
  }
  const years = Math.floor(rounded / 12);
  const months = rounded % 12;
  const yearPart = years === 1 ? '1 year' : `${years} years`;
  if (months === 0) {
    return yearPart;
  }
  const shortYear = years === 1 ? '1 yr' : `${years} yrs`;
  const shortMonth = months === 1 ? '1 mo' : `${months} mos`;
  return `${shortYear} ${shortMonth}`;
}

/**
 * Parse a pet age string or number into totalMonths, decimalYears, and display string.
 * Returns { totalMonths, ageNumeric, ageDisplay } or { error }.
 */
function parsePetAge(rawInput) {
  if (rawInput === null || rawInput === undefined) {
    return { error: AGE_VALIDATION_ERROR };
  }

  let totalMonths = null;

  if (typeof rawInput === 'number') {
    if (!Number.isFinite(rawInput) || rawInput <= 0) {
      return { error: AGE_VALIDATION_ERROR };
    }
    totalMonths = Math.round(rawInput * 12);
  } else {
    const text = String(rawInput).trim();
    if (!text) {
      return { error: AGE_VALIDATION_ERROR };
    }

    // 1. Compound years + months: "1 year 6 months", "1 yr 4 mos", "1y 4m", "2 years, 3 months"
    const compoundMatch = text.match(
      /^(\d+(?:\.\d+)?)\s*(?:years?|yrs?|y)\s*,?\s*(\d+)\s*(?:months?|mos?|m)$/i
    );
    if (compoundMatch) {
      const years = Number(compoundMatch[1]);
      const months = Number(compoundMatch[2]);
      if (Number.isFinite(years) && Number.isFinite(months) && years >= 0 && months >= 0) {
        totalMonths = Math.round(years * 12) + months;
      }
    }

    // 2. Months only: "5 months", "5 mos", "5m", "5 mo"
    if (totalMonths === null) {
      const monthsMatch = text.match(/^(\d+(?:\.\d+)?)\s*(?:months?|mos?|m)$/i);
      if (monthsMatch) {
        const months = Number(monthsMatch[1]);
        if (Number.isFinite(months)) {
          totalMonths = Math.round(months);
        }
      }
    }

    // 3. Years only (explicit unit or plain number/decimal): "2", "2 years", "0.5", "1.5 yrs"
    if (totalMonths === null) {
      const yearsMatch = text.match(/^(\d+(?:\.\d+)?)(?:\s*(?:years?|yrs?|y))?$/i);
      if (yearsMatch) {
        const years = Number(yearsMatch[1]);
        if (Number.isFinite(years)) {
          totalMonths = Math.round(years * 12);
        }
      }
    }
  }

  if (totalMonths === null || !Number.isFinite(totalMonths) || totalMonths <= 0 || totalMonths > MAX_AGE_MONTHS) {
    return { error: AGE_VALIDATION_ERROR };
  }

  const ageNumeric = Number((totalMonths / 12).toFixed(2));
  const ageDisplay = formatMonths(totalMonths);
  return { totalMonths, ageNumeric, ageDisplay };
}

/**
 * Resolve age + optional age_display from a request payload.
 */
function resolvePetAgeInput(rawAge, rawAgeDisplay) {
  const displayStr = rawAgeDisplay != null ? String(rawAgeDisplay).trim() : '';
  if (displayStr) {
    const parsedDisplay = parsePetAge(displayStr);
    if (!parsedDisplay.error) {
      return parsedDisplay;
    }
  }
  return parsePetAge(rawAge);
}

/**
 * Format stored DB age / age_display for API presentation, keeping backward compatibility.
 */
function formatPetAgeForDisplay(rawAge, rawAgeDisplay) {
  const displayStr = rawAgeDisplay != null ? String(rawAgeDisplay).trim() : '';
  if (displayStr) {
    const parsed = parsePetAge(displayStr);
    return parsed.error ? displayStr : parsed.ageDisplay;
  }

  if (rawAge === null || rawAge === undefined || rawAge === '') {
    return null;
  }

  const num = Number(rawAge);
  if (Number.isFinite(num)) {
    if (num <= 0) return '< 1 year';
    return formatMonths(Math.round(num * 12));
  }

  const parsed = parsePetAge(String(rawAge));
  if (!parsed.error) return parsed.ageDisplay;
  return String(rawAge).trim();
}

module.exports = {
  AGE_VALIDATION_ERROR,
  formatMonths,
  parsePetAge,
  resolvePetAgeInput,
  formatPetAgeForDisplay,
};
