// A short number is read without writing it back. These check that it is
// the same `Double`, bit for bit, as the one read by writing it back.

///|
/// Fails if the short way reads `text` differently. Returns whether the
/// short way read it at all.
fn check_short(text : String) -> Bool raise {
  guard is_number(text) else { raise Failure("not a number: \{text}") }
  let short = short_number(text)
  if short.is_nan() {
    return false
  }
  guard Number::written_back(text) is Double(slow) else {
    raise Failure(
      "\{text}: a `Double` does not hold it, but it was read as \{short}",
    )
  }
  if short.reinterpret_as_int64() != slow.reinterpret_as_int64() {
    raise Failure("\{text}: read as \{short}, written back as \{slow}")
  }
  true
}

///|
test "short numbers are the numbers read by writing them back" {
  for
    text in [
      "0", "-0", "0.0", "-0.0", "0e0", "0e22", "-0e-22", "1", "-1", "0.1", "0.3",
      "1e22", "1e-22", "123456789012345", "999999999999999", "0.000000000000001",
      "0.000000000000000000001", "123456789012345e22", "999999999999999e-22", "9.99999999999999e22",
      "1.00000000000000", "4.35", "0.07", "8.41e21", "5e-1", "1E+5", "1e+05", "1e0000000000000000000000005",
      "100000000000000", "1.7976931348623e22",
    ] {
    assert_true(check_short(text))
  }
  // Not short: too many digits, or a power of ten that is not exact.
  for
    text in [
      "1234567890123456", "0.1234567890123456", "1e23", "1e-23", "1e400", "1e-400",
      "1000000000000000", "9007199254740993", "1e99999999999999999999", "2.2250738585072e-22",
    ] {
    assert_false(check_short(text))
  }
}

///|
test "short numbers, many of them" {
  // A fixed sequence, so that a failure can be read again.
  let mut seed = 20261204L
  fn next(bound : Int32) -> Int32 {
    seed = (seed * 6364136223846793005L + 1442695040888963407L) &
      0x7FFFFFFFFFFFFFFFL
    ((seed >> 33) % bound.to_int64()).to_int()
  }

  let mut read = 0
  for _ in 0..<200000 {
    let text = StringBuilder()
    if next(4) == 0 {
      text.write_char('-')
    }
    // `0`, or digits that do not start with `0`.
    let whole = next(17)
    if whole == 0 {
      text.write_char('0')
    } else {
      text.write_char((next(9) + '1').unsafe_to_char())
      for _ in 1..<whole {
        text.write_char((next(10) + '0').unsafe_to_char())
      }
    }
    if next(2) == 0 {
      text.write_char('.')
      for _ in 0..<=next(17 - whole) {
        text.write_char((next(10) + '0').unsafe_to_char())
      }
    }
    if next(2) == 0 {
      text.write_char(if next(2) == 0 { 'e' } else { 'E' })
      match next(3) {
        0 => text.write_char('+')
        1 => text.write_char('-')
        _ => ()
      }
      text.write_string(next(40).to_string())
    }
    if check_short(text.to_string()) {
      read += 1
    }
  }
  // Most of them are short enough.
  assert_true(read > 100000)
}
