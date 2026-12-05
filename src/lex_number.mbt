// The form of a number, and whether two texts are the same number.

///|
/// Whether the text has the form of a number: an optional `-`, then `0` or
/// digits that do not start with `0`, then an optional fraction (`.` and
/// digits), then an optional exponent (`e` or `E`, an optional sign, and
/// digits).
fn is_number(s : StringView) -> Bool {
  let n = s.length()
  let mut i = 0
  if i < n && s.unsafe_get(i) == '-' {
    i += 1
  }
  guard i < n && is_digit(s.unsafe_get(i)) else { return false }
  if s.unsafe_get(i) == '0' {
    i += 1
  } else {
    i = skip_digits(s, i)
  }
  if i < n && s.unsafe_get(i) == '.' {
    guard i + 1 < n && is_digit(s.unsafe_get(i + 1)) else { return false }
    i = skip_digits(s, i + 1)
  }
  if i < n && (s.unsafe_get(i) == 'e' || s.unsafe_get(i) == 'E') {
    i += 1
    if i < n && (s.unsafe_get(i) == '+' || s.unsafe_get(i) == '-') {
      i += 1
    }
    guard i < n && is_digit(s.unsafe_get(i)) else { return false }
    i = skip_digits(s, i)
  }
  i == n
}

///|
/// The index of the first unit at or after `from` that is not a digit.
fn skip_digits(s : StringView, from : Int32) -> Int32 {
  for i = from {
    if i < s.length() && is_digit(s.unsafe_get(i)) {
      continue i + 1
    }
    break i
  }
}

///|
/// Where the digits of a number are in its text, and how large it is: the
/// number is `0.d₁d₂… × 10^exponent`, where `d₁d₂…` are its digits without
/// the zeros they start and end with. Zero has no digits.
#valtype
priv struct Decimal {
  negative : Bool
  /// The digits are in `text[from:to]`, where a `.` may be among them.
  from : Int32
  to : Int32
  /// How many digits there are.
  count : Int32
  exponent : Int64
}

///|
/// An exponent is not read past this. A text with a larger one is not the
/// same number as anything a `Double` writes.
const EXPONENT_LIMIT : Int64 = 1000000000L

///|
/// Reads a text that has the form of a number, or the form a `Double` is
/// written in, which may have a `+` in its exponent. Nothing is copied.
fn Decimal::read(s : StringView) -> Decimal {
  let n = s.length()
  let negative = n > 0 && s.unsafe_get(0) == '-'
  // The digits and the `.`, up to the exponent. `seen` counts the digits.
  // `lead` is how many come before the first that is not `0`, at `from`.
  // The last that is not `0` is before `to`, and is digit number `last`.
  let mut i = if negative { 1 } else { 0 }
  let mut seen = 0
  let mut whole = -1
  let mut from = -1
  let mut lead = 0
  let mut to = 0
  let mut last = 0
  while i < n {
    let c = s.unsafe_get(i)
    if c == '.' {
      whole = seen
    } else if is_digit(c) {
      if c != '0' {
        if from < 0 {
          from = i
          lead = seen
        }
        to = i + 1
        last = seen + 1
      }
      seen += 1
    } else {
      break
    }
    i += 1
  }
  guard from >= 0 else {
    return { negative: false, from: 0, to: 0, count: 0, exponent: 0L, }
  }
  // Without a `.`, every digit is before it.
  if whole < 0 {
    whole = seen
  }
  let mut exponent = (whole - lead).to_int64()
  if i < n {
    // `e` or `E`
    i += 1
    let mut minus = false
    if i < n && (s.unsafe_get(i) == '+' || s.unsafe_get(i) == '-') {
      minus = s.unsafe_get(i) == '-'
      i += 1
    }
    let mut written = 0L
    while i < n {
      if written < EXPONENT_LIMIT {
        written = written * 10L + (s.unsafe_get(i).to_int() - '0').to_int64()
      }
      i += 1
    }
    exponent += if minus { -written } else { written }
  }
  { negative, from, to, count: last - lead, exponent, }
}

///|
/// Whether `self`, read from `a`, and `other`, read from `b`, are the same
/// number: `1.0` and `1`, `1e3` and `1000`, `-0` and `0`.
fn Decimal::same(
  self : Decimal,
  a : StringView,
  other : Decimal,
  b : StringView,
) -> Bool {
  guard self.negative == other.negative &&
    self.count == other.count &&
    self.exponent == other.exponent else {
    return false
  }
  // The digits of the two, one by one. A `.` among them is passed over.
  for i = self.from, j = other.from {
    if i >= self.to {
      break true
    }
    let c = a.unsafe_get(i)
    if c == '.' {
      continue i + 1, j
    }
    let d = b.unsafe_get(j)
    if d == '.' {
      continue i, j + 1
    }
    if c != d {
      break false
    }
    continue i + 1, j + 1
  }
}

///|
/// A `Double` is written with at most this many digits. A number with more
/// is not the same number as any `Double` written back.
const WRITTEN_DIGITS : Int32 = 17

///|
/// Whether no `Double` is this number: it has too many digits, or it is
/// larger than the largest `Double`, or it is not zero and less than half
/// the smallest. This is told without reading the number as a `Double`,
/// which takes long at the two ends.
///
/// The largest `Double` is `0.17…e309`, and the smallest `0.5e-323`.
fn Decimal::is_out_of_reach(self : Decimal) -> Bool {
  self.count > WRITTEN_DIGITS ||
  self.exponent > 309L ||
  (self.count > 0 && self.exponent < -323L)
}

///|
/// The powers of ten that a `Double` holds exactly.
let exact_powers_of_ten : FixedArray[Double] = [
  1.0e0, 1.0e1, 1.0e2, 1.0e3, 1.0e4, 1.0e5, 1.0e6, 1.0e7, 1.0e8, 1.0e9, 1.0e10, 1.0e11,
  1.0e12, 1.0e13, 1.0e14, 1.0e15, 1.0e16, 1.0e17, 1.0e18, 1.0e19, 1.0e20, 1.0e21,
  1.0e22,
]

///|
/// A `Double` holds any number of this many digits: written back, it is the
/// same number.
const EXACT_DIGITS : Int32 = 15

///|
/// The `Double` that a short text in the form of a number is, without
/// writing it back to compare. NaN when the text is not short enough to be
/// sure, which says nothing about the number.
///
/// With at most `EXACT_DIGITS` digits, the digits are an integer that a
/// `Double` holds exactly. So is a power of ten up to 22. One multiplication
/// or division of the two is then rounded once, to the nearest `Double`, and
/// a `Double` that near to so few digits is written back as the same number.
fn short_number(s : StringView) -> Double {
  let n = s.length()
  let negative = s.unsafe_get(0) == '-'
  // The digits as one integer, which a `Double` holds exactly while they are
  // so few, how many there are without the zeros they
  // start with, and how many follow the `.`.
  let (at, digits, after_point) = for i = (if negative { 1 } else { 0 }), digits = 0.0, count = 0, after_point = 0, in_fraction = false {
    if i >= n {
      break (i, digits, after_point)
    }
    let c = s.unsafe_get(i)
    if c == '.' {
      continue i + 1, digits, count, after_point, true
    }
    if !is_digit(c) {
      break (i, digits, after_point)
    }
    if count == EXACT_DIGITS {
      return @double.not_a_number
    }
    let digits = digits * 10.0 + (c.to_int() - '0').to_double()
    continue i + 1,
      digits,
      if digits == 0.0 {
        0
      } else {
        count + 1
      },
      if in_fraction {
        after_point + 1
      } else {
        after_point
      },
      in_fraction
  }
  // `e` or `E`, an optional sign, and digits. More than 22 is not read on.
  let exponent = if at < n {
    let minus = s.unsafe_get(at + 1) == '-'
    let from = if s.unsafe_get(at + 1) is ('+' | '-') { at + 2 } else { at + 1 }
    let written = for i = from, written = 0 {
      if i >= n {
        break written
      }
      if written > 22 {
        return @double.not_a_number
      }
      continue i + 1, written * 10 + (s.unsafe_get(i).to_int() - '0')
    }
    if minus {
      -written
    } else {
      written
    }
  } else {
    0
  }
  let power = exponent - after_point
  let value = if digits == 0.0 {
    0.0
  } else if power >= 0 && power <= 22 {
    digits * exact_powers_of_ten[power]
  } else if power < 0 && power >= -22 {
    digits / exact_powers_of_ten[-power]
  } else {
    return @double.not_a_number
  }
  if negative {
    -value
  } else {
    value
  }
}
