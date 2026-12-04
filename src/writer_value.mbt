// Writing a value: on a line, or inside brackets.

///|
/// Writes the value of a line at `depth`, without the final line break.
/// `after_dash` says it comes right after `- `, where a string that is like
/// another list object, or an object, has to be quoted.
fn write_value(
  out : StringBuilder,
  value : Value,
  depth : Int32,
  after_dash : Bool,
) -> Unit raise WriteError {
  match value {
    Raw(String(text)) => write_string_value(out, text, depth, after_dash)
    Raw(Boolean(flag)) => out.write_string(if flag { "true" } else { "false" })
    Raw(Null) => out.write_string("null")
    Raw(Number(number)) => out.write_string(number.to_string())
    Inline(inline) => write_inline(out, inline, 1)
  }
}

///|
/// Writes a string as the value of a line: plain, quoted, or, when it has a
/// line break, as a multi-line value.
fn write_string_value(
  out : StringBuilder,
  text : String,
  depth : Int32,
  after_dash : Bool,
) -> Unit raise WriteError {
  check_string(text)
  if !text.contains("\n") {
    let plain = if after_dash {
      is_plain_after_dash(text)
    } else {
      is_plain(text)
    }
    if plain {
      out.write_string(text)
    } else {
      write_quoted(out, text)
    }
    return
  }
  // Multi-line: a line of only `"`, the lines one tab deeper, a line of only `"`.
  out.write_string("\"\n")
  write_value_lines(out, text, () => indent(out, depth + 1))
  indent(out, depth + 1)
  out.write_char('"')
}

///|
/// Fails on a string that no text can hold: one with half of a surrogate pair.
fn check_string(text : String) -> Unit raise WriteError {
  if has_half_pair(text) {
    raise WriteError("a value has half of a surrogate pair")
  }
}
