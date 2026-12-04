// Writing a value in brackets, `[…]` or `{…}`.

///|
/// Writes a value in brackets, `[a, "b c", [d]]` or `{x: 1, y!}`. `depth`
/// says how deep it is nested: 1 for the outermost.
fn write_inline(
  out : StringBuilder,
  inline : Inline,
  depth : Int32,
) -> Unit raise WriteError {
  if depth > MAX_NESTING {
    raise WriteError("values in brackets more than \{MAX_NESTING} deep")
  }
  match inline {
    List(values) => {
      out.write_char('[')
      for i, value in values {
        if i > 0 {
          out.write_string(", ")
        }
        write_inline_value(out, value, depth)
      }
      out.write_char(']')
    }
    Objects(pairs) => {
      out.write_char('{')
      for i, pair in pairs {
        if i > 0 {
          out.write_string(", ")
        }
        write_name(out, pair.name, is_plain_pair_name)
        if pair.value is Raw(Null) {
          out.write_char('!')
        } else {
          out.write_string(": ")
          write_inline_value(out, pair.value, depth)
        }
      }
      out.write_char('}')
    }
  }
}

///|
/// Writes one value inside brackets.
fn write_inline_value(
  out : StringBuilder,
  value : Value,
  depth : Int32,
) -> Unit raise WriteError {
  match value {
    Raw(String(text)) => {
      check_string(text)
      if is_plain_inline_value(text) {
        out.write_string(text)
      } else {
        write_quoted(out, text)
      }
    }
    Raw(Boolean(flag)) => out.write_string(if flag { "true" } else { "false" })
    Raw(Null) => out.write_string("null")
    Raw(Number(number)) => out.write_string(number.to_string())
    Inline(inline) => write_inline(out, inline, depth + 1)
  }
}
