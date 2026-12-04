// Writing a value in brackets, `[…]` or `{…}`.

///|
/// Writes objects in brackets: `[a, "b c", x: 1]` when one of them has no
/// name, and `{x: 1, y!}` when all have one. `depth` says how deep the
/// brackets are nested: 1 for the outermost.
///
/// Fails if one of the objects has children: nothing is nested in brackets.
fn write_inline(
  out : StringBuilder,
  objects : Array[Object],
  depth : Int32,
) -> Unit raise WriteError {
  if depth > MAX_NESTING {
    raise WriteError("values in brackets more than \{MAX_NESTING} deep")
  }
  let mut list = false
  for object in objects {
    if object.name is None {
      list = true
    }
  }
  out.write_char(if list { '[' } else { '{' })
  for i, object in objects {
    if i > 0 {
      out.write_string(", ")
    }
    if object.children is Some(_) {
      raise WriteError(
        "an object that has to be written in brackets has children",
      )
    }
    match object.name {
      Some(name) => {
        write_name(out, name, is_plain_pair_name)
        if object.value is Raw(Null) {
          out.write_char('!')
        } else {
          out.write_string(": ")
          write_inline_value(out, object.value, depth, is_plain_inline_value)
        }
      }
      // Without a name, a string that is exactly an object is quoted.
      None =>
        write_inline_value(out, object.value, depth, is_plain_inline_list_value)
    }
  }
  out.write_char(if list { ']' } else { '}' })
}

///|
/// Writes one value inside brackets. `is_plain` says whether a string reads
/// back as itself without quotes where it is written.
fn write_inline_value(
  out : StringBuilder,
  value : Value,
  depth : Int32,
  is_plain : (String) -> Bool,
) -> Unit raise WriteError {
  match value {
    Raw(String(text)) => {
      check_string(text)
      if is_plain(text) {
        out.write_string(text)
      } else {
        write_quoted(out, text)
      }
    }
    Raw(Boolean(flag)) => out.write_string(if flag { "true" } else { "false" })
    Raw(Null) => out.write_string("null")
    Raw(Number(number)) => out.write_string(number.to_string())
    Objects(objects) => write_inline(out, objects, depth + 1)
  }
}
