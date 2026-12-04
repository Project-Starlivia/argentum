// The form of a number, and whether two texts are the same number.

///|
/// Whether the text has the form of a number: an optional `-`, then `0` or
/// digits that do not start with `0`, then an optional fraction (`.` and
/// digits), then an optional exponent (`e` or `E`, an optional sign, and
/// digits).
fn is_number(s : StringView) -> Bool {
  let n = s.length()
  let mut i = 0
  if i < n && s[i] == '-' {
    i += 1
  }
  guard i < n && is_digit(s[i]) else { return false }
  if s[i] == '0' {
    i += 1
  } else {
    i = skip_digits(s, i)
  }
  if i < n && s[i] == '.' {
    guard i + 1 < n && is_digit(s[i + 1]) else { return false }
    i = skip_digits(s, i + 1)
  }
  if i < n && (s[i] == 'e' || s[i] == 'E') {
    i += 1
    if i < n && (s[i] == '+' || s[i] == '-') {
      i += 1
    }
    guard i < n && is_digit(s[i]) else { return false }
    i = skip_digits(s, i)
  }
  i == n
}

///|
/// The index of the first unit at or after `from` that is not a digit.
fn skip_digits(s : StringView, from : Int32) -> Int32 {
  for i = from {
    if i < s.length() && is_digit(s[i]) {
      continue i + 1
    }
    break i
  }
}

///|
/// A number as `digits × 10^exponent`, where `digits` neither starts nor
/// ends with `0`. Zero has no digits.
priv struct Decimal {
  negative : Bool
  digits : String
  exponent : Int64
}

///|
/// An exponent is not read past this. A text with a larger one is not the
/// same number as anything a `Double` writes.
const EXPONENT_LIMIT : Int64 = 1000000000L

///|
/// Reads a text that has the form of a number, or the form a `Double` is
/// written in, which may have a `+` in its exponent.
fn Decimal::read(s : StringView) -> Decimal {
  let n = s.length()
  let mut i = 0
  let negative = n > 0 && s[0] == '-'
  if negative {
    i = 1
  }
  let digits = StringBuilder()
  // How many digits were written after the `.`.
  let mut after_point = 0L
  let mut in_fraction = false
  // Zeros that are written only if a digit other than `0` follows them.
  let mut zeros = 0
  let mut any = false
  while i < n && (is_digit(s[i]) || s[i] == '.') {
    let c = s[i]
    i += 1
    if c == '.' {
      in_fraction = true
      continue
    }
    if in_fraction {
      after_point += 1L
    }
    if c == '0' {
      if any {
        zeros += 1
      }
      continue
    }
    for _ in 0..<zeros {
      digits.write_char('0')
    }
    zeros = 0
    any = true
    digits.write_char(c.to_int().unsafe_to_char())
  }
  // The zeros left over are at the end: they move into the exponent.
  let mut exponent = zeros.to_int64() - after_point
  if i < n {
    // `e` or `E`
    i += 1
    let mut minus = false
    if i < n && (s[i] == '+' || s[i] == '-') {
      minus = s[i] == '-'
      i += 1
    }
    let mut written = 0L
    while i < n {
      if written < EXPONENT_LIMIT {
        written = written * 10L + (s[i].to_int() - '0').to_int64()
      }
      i += 1
    }
    exponent += if minus { -written } else { written }
  }
  if any {
    { negative, digits: digits.to_string(), exponent, }
  } else {
    { negative: false, digits: "", exponent: 0L, }
  }
}

///|
/// Whether two texts are the same number: `1.0` and `1`, `1e3` and `1000`,
/// `-0` and `0`.
fn same_number(a : StringView, b : StringView) -> Bool {
  let (a, b) = (Decimal::read(a), Decimal::read(b))
  a.negative == b.negative && a.digits == b.digits && a.exponent == b.exponent
}
