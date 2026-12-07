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

///|
/// Whether two texts are the same number.
fn same(a : String, b : String) -> Bool {
  Decimal::read(a).same(a, Decimal::read(b), b)
}

///|
test "the same number, written in two ways" {
  for
    pair in [
      ("1", "1.0"),
      ("1", "1e0"),
      ("1000", "1e3"),
      ("1000", "1e+3"),
      ("1000", "0.001e6"),
      ("0.001", "1e-3"),
      ("0.001", "10E-4"),
      ("12.5", "1.25e1"),
      ("12.5", "0.125e2"),
      ("12.5", "125e-1"),
      ("12.5", "12.50"),
      ("12.5", "1250.0e-2"),
      ("-12.5", "-1.25e+1"),
      ("0", "-0"),
      ("0", "0.0"),
      ("0", "0e5"),
      ("-0.0", "0e-5"),
      ("100", "1e2"),
      ("1.05", "105e-2"),
      ("10.5", "1.05e1"),
      ("1e22", "10000000000000000000000"),
      ("1.2345678901234567e+22", "12345678901234567000000"),
      ("5e-324", "0.5e-323"),
    ] {
    let (a, b) = pair
    assert_true(same(a, b))
    assert_true(same(b, a))
  }
}

///|
test "two numbers that are not the same" {
  for
    pair in [
      ("1", "-1"),
      ("1", "10"),
      ("1", "0.1"),
      ("1", "1.1"),
      ("1", "0"),
      ("12.5", "1.25"),
      ("12.5", "125"),
      ("12.5", "12.51"),
      ("12.5", "12.4"),
      ("1.05", "1.5"),
      ("1.05", "15e-1"),
      ("105", "15"),
      ("1e3", "1e4"),
      ("1e3", "1e-3"),
      ("0.1", "0.01"),
      ("123", "124"),
      ("123", "1230"),
      ("123", "1203"),
      ("1e1000000001", "1e1000000002e"),
    ] {
    let (a, b) = pair
    assert_false(same(a, b))
    assert_false(same(b, a))
  }
}

///|
test "a number no Double is, told without reading it" {
  fn out(text : String) -> Bool {
    Decimal::read(text).is_out_of_reach()
  }

  for
    text in [
      "1e309", "0.1e310", "10e308", "1e400", "-1e400", "1e99999999999999999999",
      "1e-325", "0.1e-324", "9.9e-325", "1e-400", "-1e-99999999999999999999", "123456789012345678",
      "1.00000000000000001", "0.000123456789012345678",
    ] {
    assert_true(out(text))
  }
  // These are read: some of them are a `Double`, and some are not.
  for
    text in [
      "0", "0e400", "0e-400", "1", "1e308", "9e308", "0.9e309", "5e-324", "1e-323",
      "0.5e-323", "1e-324", "9.9e-324", "12345678901234567", "1234567890123456700000",
      "0.00012345678901234567",
    ] {
    assert_false(out(text))
  }
}
