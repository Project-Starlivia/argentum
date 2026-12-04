// Writing gives one text for one tree. How a value is written, in brackets
// or on nested lines, is decided here: the tree does not say.

///|
/// How long a line may be for its value to be written in brackets, counted
/// in UTF-16 code units, with a tab as one.
const MAX_WIDTH : Int32 = 80

///|
/// Writes a document as `.ag` text. Reading the text back gives the same
/// document.
///
/// Where the same thing can be written in more than one way, it is written
/// in one:
///
/// - an object without a name is written after `- `, and an object with a
///   name is written without it
/// - a name with the value null and no children is `name!`, not `name: null`
/// - a string is written without quotes when it reads back as itself
/// - a number is written the way a `Double` is, so `1.0` is written `1`
/// - a value that is objects is written in brackets on one line when the
///   line is at most 80 long: in `[…]` when one of them has no name, and in
///   `{…}` when all have one
/// - when the line would be longer, or one of the objects has children, it
///   is written on nested lines, below `name:`
/// - where nested lines are not the value, it is written in brackets over
///   lines instead: the value of an object without a name, and the value of
///   an object that has children
///
/// What no text reads back as is an error:
///
/// - children that are empty
/// - a name or a string with half of a surrogate pair
/// - lines more than 128 tabs deep
///
/// # Example
/// ```mbt check
/// test {
///   let document : @argentum.Document = [
///     { name: Some("title"), value: String("a b"), children: None, },
///     { name: Some("closed"), value: Null, children: None, },
///     { name: None, value: Boolean(true), children: None, },
///   ]
///   inspect(
///     @argentum.stringify(document),
///     content="title: a b\nclosed!\n- true\n",
///   )
/// }
/// ```
pub fn stringify(document : Document) -> String raise WriteError {
  let out = StringBuilder()
  write_objects(out, document, 0, Line)
  out.to_string()
}

///|
/// Where an object is written, which says how one without a name is.
priv enum Place {
  /// On a line of its own: after `- `.
  Line
  /// On a line inside `[` over lines: as it is, without `- `.
  ListLine
}

///|
/// Writes objects, each on its line, `depth` tabs deep.
fn write_objects(
  out : StringBuilder,
  objects : Array[Object],
  depth : Int32,
  place : Place,
) -> Unit raise WriteError {
  for object in objects {
    write_object(out, object, depth, place)
  }
}

///|
/// Writes an object and what is nested in it.
fn write_object(
  out : StringBuilder,
  object : Object,
  depth : Int32,
  place : Place,
) -> Unit raise WriteError {
  let { name, value, children, } = object
  if children is Some([]) {
    raise WriteError("children with nothing in them")
  }
  indent(out, depth)
  // What comes before the value: `name: `, `- `, or nothing.
  let head = StringBuilder()
  match name {
    Some(name) => {
      write_name(head, name, is_plain_name)
      if !(value is Null && children is None) {
        head.write_string(": ")
      }
    }
    None => if place is Line { head.write_string("- ") }
  }
  let head = head.to_string()
  match (name, value, children) {
    (Some(_), Null, None) => {
      out.write_string(head)
      out.write_string("!\n")
    }
    (_, Objects(objects), _) => {
      // On one line when it can be and the line is short enough.
      let width = depth + head.length()
      match inline_text(objects) {
        // Past the last tab a line can have, it cannot be anywhere else.
        Some(text) if objects.is_empty() ||
          width + text.length() <= MAX_WIDTH ||
          depth >= MAX_NESTING => {
          out.write_string(head)
          out.write_string(text)
          out.write_char('\n')
        }
        // The nested lines are the value only below `name:`.
        _ if name is Some(_) && children is None => {
          out.write_string(head.trim_end(chars=" ").to_owned())
          out.write_char('\n')
          write_objects(out, objects, depth + 1, Line)
        }
        _ => {
          out.write_string(head)
          write_brackets(out, objects, depth)
        }
      }
    }
    (_, String(text), _) => {
      out.write_string(head)
      write_string_value(
        out,
        text,
        depth,
        match (name, place) {
          (Some(_), _) => is_plain
          (None, Line) => is_plain_after_dash
          (None, ListLine) => is_plain_list_line
        },
      )
      out.write_char('\n')
    }
    (_, Boolean(flag), _) =>
      write_word(out, head, if flag { "true" } else { "false" })
    (_, Null, _) => write_word(out, head, "null")
    (_, Number(number), _) => write_word(out, head, number.to_string())
  }
  if children is Some(children) {
    write_objects(out, children, depth + 1, Line)
  }
}

///|
/// Writes objects in brackets over lines, after what is already written of
/// the line that opens them, which is `depth` tabs deep: `[` when one of
/// them has no name, and `{` when all have one.
fn write_brackets(
  out : StringBuilder,
  objects : Array[Object],
  depth : Int32,
) -> Unit raise WriteError {
  let list = has_no_name(objects)
  out.write_string(if list { "[\n" } else { "{\n" })
  write_objects(out, objects, depth + 1, if list { ListLine } else { Line })
  indent(out, depth + 1)
  out.write_string(if list { "]\n" } else { "}\n" })
}

///|
/// Whether one of the objects has no name.
fn has_no_name(objects : Array[Object]) -> Bool {
  for object in objects {
    if object.name is None {
      return true
    }
  }
  false
}

///|
/// The objects in brackets on one line, or `None` if they cannot be written
/// so.
fn inline_text(objects : Array[Object]) -> String? {
  let text = StringBuilder()
  try write_inline(text, objects, 1) catch {
    _ => None
  } noraise {
    _ => Some(text.to_string())
  }
}

///|
/// Writes the tabs a line starts with. Fails past the depth a line can have.
fn indent(out : StringBuilder, depth : Int32) -> Unit raise WriteError {
  if depth > MAX_NESTING {
    raise WriteError("lines more than \{MAX_NESTING} tabs deep")
  }
  for _ in 0..<depth {
    out.write_char('\t')
  }
}

///|
/// Writes a name: as it is if it reads back as itself, and in quotes
/// otherwise. `is_plain` says which, for where the name is written.
fn write_name(
  out : StringBuilder,
  name : String,
  is_plain : (String) -> Bool,
) -> Unit raise WriteError {
  if has_half_pair(name) {
    raise WriteError("a name has half of a surrogate pair")
  }
  if is_plain(name) {
    out.write_string(name)
  } else {
    write_quoted(out, name)
  }
}
