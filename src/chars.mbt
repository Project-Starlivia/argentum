// Characters, as the code points that the lines are kept in.

///|
fn is_whitespace(c : Int32) -> Bool {
  c == 0x20 || c == 0x09
}

///|
fn check_chars(
  s : Array[Int32],
  end : Int32,
  line : Int32,
) -> Unit raise ParseError {
  for i = 0; i < end; i = i + 1 {
    let c = s[i]
    if (c < 0x20 && c != 0x09) || c == 0x7F {
      raise fail(
        BadChar,
        line,
        i,
        i + 1,
        "control character U+\{hex(c, 4)}",
        help="write it as `\\u{\{hex(c, 1)}}` inside quotes",
      )
    }
    // A string can hold half of a surrogate pair, which is not a character.
    if is_surrogate(c) {
      raise fail(
        BadChar,
        line,
        i,
        i + 1,
        "half of a surrogate pair, U+\{hex(c, 4)}",
      )
    }
  }
}

///|
/// Upper-case hex, at least `width` digits.
fn hex(value : Int32, width : Int32) -> String {
  let digits = "0123456789ABCDEF"
  let out : Array[Char] = []
  let mut rest = value
  while rest > 0 || out.length() < width {
    out.push(digits.at(rest % 16).to_int().unsafe_to_char())
    rest = rest / 16
  }
  out.rev_in_place()
  String::from_array(out)
}

///|
fn is_lower(c : Int32) -> Bool {
  c >= 0x61 && c <= 0x7A
}

///|
fn is_digit(c : Int32) -> Bool {
  c >= 0x30 && c <= 0x39
}
