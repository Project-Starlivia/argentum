// How a `Number` is read from its text, and written as it.

///|
/// Reads the text of a number: `0`, `-1`, `1.5`, `1e3`, and `inf`, `-inf`,
/// `nan`. `None` if the text does not have the form of a number.
///
/// The number is a `Double` when a `Double` holds it: when the `Double`,
/// written back, is the same number. Otherwise the text is kept as it is.
///
/// # Example
/// ```mbt check
/// test {
///   assert_true(@argentum.Number::parse("1e3") is Some(Double(1000)))
///   assert_true(
///     @argentum.Number::parse("9007199254740993")
///     is Some(Text("9007199254740993")),
///   )
///   assert_true(@argentum.Number::parse("0x10") is None)
/// }
/// ```
pub fn Number::parse(text : StringView) -> Number? {
  guard is_number(text) else {
    return match text {
      "inf" => Some(Double(@double.infinity))
      "-inf" => Some(Double(@double.neg_infinity))
      "nan" => Some(Double(@double.not_a_number))
      _ => None
    }
  }
  // A short text is told without writing it back, which is most of the work.
  let short = short_number(text)
  if short.is_nan() {
    Some(Number::written_back(text))
  } else {
    Some(Double(short))
  }
}

///|
/// Reads a text that has the form of a number, by writing the `Double` back
/// and comparing: it is a `Double` when that is the same number.
fn Number::written_back(text : StringView) -> Number {
  let decimal = Decimal::read(text)
  if decimal.is_out_of_reach() {
    return Text(text.to_owned())
  }
  let value = try @string.parse_double(text) catch {
    // Too large for a `Double`.
    _ => return Text(text.to_owned())
  } noraise {
    value => value
  }
  if value.is_inf() {
    return Text(text.to_owned())
  }
  let written = value.to_string()
  if decimal.same(text, Decimal::read(written), written) {
    Double(value)
  } else {
    Text(text.to_owned())
  }
}

///|
/// The number as a `Double`. For a number a `Double` cannot hold, it is the
/// nearest one: an infinity when the number is too large.
pub fn Number::to_double(self : Number) -> Double {
  match self {
    Double(value) => value
    Text(text) =>
      try @string.parse_double(text) catch {
        _ => if text.has_prefix("-") { -1.0 / 0.0 } else { 1.0 / 0.0 }
      } noraise {
        value => value
      }
  }
}

///|
/// The number as it is written in a file.
pub fn Number::to_string(self : Number) -> String {
  match self {
    Double(value) =>
      if value.is_nan() {
        "nan"
      } else if value.is_inf() {
        if value > 0 {
          "inf"
        } else {
          "-inf"
        }
      } else {
        value.to_string()
      }
    Text(text) => text
  }
}

///|
pub impl Show for Number with fn output(self, logger) {
  logger.write_string(self.to_string())
}
