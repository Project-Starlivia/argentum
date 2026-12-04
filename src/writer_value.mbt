// Writing a value: on a line, or inside brackets.

///|
/// Writes the value of a line at `depth`, without the final line break.
/// `after_dash` says it comes right after `- `, where a string that is like
/// another list item, or a named form, has to be quoted.
fn write_value(
  out : StringBuilder,
  value : Value,
  depth : Int32,
  after_dash : Bool,
) -> Unit raise WriteError {
  match value {
    Raw(String(text)) => write_string_value(out, text, depth, after_dash)
    Raw(raw) => write_raw(out, raw)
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
  let n = text.length()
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
  let mut start = 0
  for end in 0..<=n {
    if end < n && text.at(end) != '\n' {
      continue
    }
    if end > start {
      indent(out, depth + 1)
      write_escaped(out, text, start, end, true)
    }
    out.write_char('\n')
    start = end + 1
  }
  indent(out, depth + 1)
  out.write_char('"')
}

///|
/// Writes a value that is not a string and not made of other values. It is
/// written the same way everywhere.
fn write_raw(out : StringBuilder, raw : RawValue) -> Unit raise WriteError {
  match raw {
    String(text) => {
      check_string(text)
      write_quoted(out, text)
    }
    Boolean(true) => out.write_string("true")
    Boolean(false) => out.write_string("false")
    Null => out.write_string("null")
    Number(number) => {
      let text = number.to_string()
      // `Number` is only made in ways that keep this true.
      if !is_number(text) {
        raise WriteError("not a number: `\{text}`")
      }
      out.write_string(text)
    }
  }
}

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
    List(items) => {
      out.write_char('[')
      for i, item in items {
        if i > 0 {
          out.write_string(", ")
        }
        write_inline_value(out, item, depth)
      }
      out.write_char(']')
    }
    Object(pairs) => {
      out.write_char('{')
      for i, pair in pairs {
        if i > 0 {
          out.write_string(", ")
        }
        write_name(out, pair.name, is_plain_inline_name)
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
      if is_plain_item(text) {
        out.write_string(text)
      } else {
        write_quoted(out, text)
      }
    }
    Raw(raw) => write_raw(out, raw)
    Inline(inline) => write_inline(out, inline, depth + 1)
  }
}

///|
/// Fails on a string that no text can hold: one with half of a surrogate pair.
fn check_string(text : String) -> Unit raise WriteError {
  if has_half_pair(text) {
    raise WriteError("a value has half of a surrogate pair")
  }
}
