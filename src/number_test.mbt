// How a `Number` is made. The expected values are written by hand.

///|
fn held(text : String) -> String {
  match @argentum.Number::parse(text) {
    Some(Double(value)) => "Double \{value}"
    Some(Text(text)) => "Text \{text}"
    None => "not a number"
  }
}

///|
test "number: a text in the form of a number is a number" {
  inspect(held("0"), content="Double 0")
  inspect(held("-1"), content="Double -1")
  inspect(held("1.5"), content="Double 1.5")
  inspect(held("1e3"), content="Double 1000")
  inspect(held("-0.5E-2"), content="Double -0.005")
  inspect(held("1E+2"), content="Double 100")
  inspect(held("0.0"), content="Double 0")
  inspect(held("0e10"), content="Double 0")
}

///|
test "number: any other text is not a number" {
  for
    text in [
      "", "-", "+1", ".5", "1.", "01", "-01", "0x10", "1_000", "1e", "1e+", "1.e3",
      "1.2.3", "NaN", "Infinity", " 1", "1 ", "１",
    ] {
    assert_eq(held(text), "not a number")
  }
}

///|
test "number: written in another way, it is the same number" {
  let one = @argentum.Number::parse("1")
  for text in ["1.0", "1e0", "10e-1", "0.1e1", "1.000", "100E-2"] {
    assert_eq(@argentum.Number::parse(text), one)
  }
  assert_eq(@argentum.Number::parse("-0"), @argentum.Number::parse("0"))
  assert_eq(@argentum.Number::parse("0.10"), @argentum.Number::parse("0.1"))
}

///|
test "number: a number a Double cannot hold keeps its text" {
  // 2^53 is held, 2^53 + 1 is not.
  inspect(held("9007199254740992"), content="Double 9007199254740992")
  inspect(held("9007199254740993"), content="Text 9007199254740993")
  inspect(
    held("0.1000000000000000000001"),
    content="Text 0.1000000000000000000001",
  )
  inspect(held("1e400"), content="Text 1e400")
  inspect(held("-1e400"), content="Text -1e400")
  inspect(held("1e-400"), content="Text 1e-400")
  inspect(held("1e99999999999999999999"), content="Text 1e99999999999999999999")
  // The largest and the smallest a Double holds.
  inspect(
    held("1.7976931348623157e308"),
    content="Double 1.7976931348623157e+308",
  )
  inspect(held("5e-324"), content="Double 5e-324")
}

///|
test "number: made by hand" {
  // A number is made as it is read.
  assert_eq(Some(@argentum.Number::Double(1.5)), @argentum.Number::parse("1.5"))
  assert_eq(
    Some(@argentum.Number::Text("1e400")),
    @argentum.Number::parse("1e400"),
  )
}

///|
test "number: inf, -inf and nan" {
  guard @argentum.Number::parse("inf") is Some(Double(up)) else {
    fail("inf is a number")
  }
  assert_true(up.is_inf() && up > 0)
  guard @argentum.Number::parse("-inf") is Some(Double(down)) else {
    fail("-inf is a number")
  }
  assert_true(down.is_inf() && down < 0)
  guard @argentum.Number::parse("nan") is Some(Double(none)) else {
    fail("nan is a number")
  }
  assert_true(none.is_nan())
  // Written exactly so.
  for
    text in [
      "Inf", "INF", "+inf", "-nan", "+nan", "NaN", "Infinity", "infinity", "in f",
    ] {
    assert_true(@argentum.Number::parse(text) is None)
  }
  // As text.
  inspect(@argentum.Number::Double(1.0 / 0.0), content="inf")
  inspect(@argentum.Number::Double(-1.0 / 0.0), content="-inf")
  inspect(@argentum.Number::Double(0.0 / 0.0), content="nan")
}

///|
test "number: as a Double, and as text" {
  let exact = @argentum.Number::parse("1e3").unwrap()
  assert_eq(exact.to_double(), 1000)
  inspect(exact.to_string(), content="1000")
  let large = @argentum.Number::parse("9007199254740993").unwrap()
  assert_eq(large.to_double(), 9007199254740992)
  inspect(large.to_string(), content="9007199254740993")
  assert_true(@argentum.Number::parse("1e400").unwrap().to_double().is_inf())
  assert_eq(@argentum.Number::parse("-1e400").unwrap().to_double(), -1.0 / 0.0)
  assert_eq(@argentum.Number::parse("1e-400").unwrap().to_double(), 0)
}

///|
test "number: shown as it is written in a file" {
  inspect(@argentum.Number::parse("1.50").unwrap(), content="1.5")
  inspect(@argentum.Number::parse("1e400").unwrap(), content="1e400")
}
