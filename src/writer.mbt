// Writing gives one text for one tree. How a value is written, in brackets
// or on nested lines, is decided here: the tree does not say.

///|
/// How long a line may be for its value to be written in brackets, counted
/// in UTF-16 code units, with its indentation.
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
///   is written on lines nested in `name:`, and for an object without a name
///   after `- `: the first object on the line of the `- `, the others below
///   it
/// - where neither can be, it is written in brackets over lines: the value
///   of an object that has children, and of an object without a name inside
///   `[` over lines
/// - lines are indented with two spaces for each object they are nested in
///
/// What no text reads back as is an error:
///
/// - children that are empty
/// - lines nested more than 128 deep
/// - a number text that `Number::parse` would not give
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
/// Writes objects, each on its line, nested `depth` deep.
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
/// Writes an object and what is nested in it. With `on_dash_line`, the
/// object follows `- ` on a line that is already indented: it is the first
/// object of a list object.
fn write_object(
  out : StringBuilder,
  object : Object,
  depth : Int32,
  place : Place,
  on_dash_line~ : Bool = false,
) -> Unit raise WriteError {
  let { name, value, children, } = object
  if children is Some([]) {
    raise WriteError("children with nothing in them")
  }
  if on_dash_line {
    check_depth_written(depth)
  } else {
    indent(out, depth)
  }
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
      let width = 2 * depth + head.length()
      match inline_text(objects) {
        // Past the depth a line can have, it cannot be anywhere else.
        Some(text) if objects.is_empty() ||
          width + text.length() <= MAX_WIDTH ||
          depth >= MAX_NESTING => {
          out.write_string(head)
          out.write_string(text)
          out.write_char('\n')
        }
        // The nested lines are the value only in `name:`.
        _ if name is Some(_) && children is None => {
          out.write_string(head.trim_end(chars=" ").to_owned())
          out.write_char('\n')
          write_objects(out, objects, depth + 1, Line)
        }
        // After `- `, the first object and what follows it are the value.
        // Inside `[` over lines no `- ` is written, and an object with
        // children needs brackets to say where its value ends.
        _ if name is None &&
          children is None &&
          place is Line &&
          objects is [first, .. rest] => {
          out.write_string(head)
          write_object(out, first, depth + 1, Line, on_dash_line=true)
          for object in rest {
            write_object(out, object, depth + 1, Line)
          }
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
    (_, Number(number), _) => write_word(out, head, number_text(number))
  }
  if children is Some(children) {
    write_objects(out, children, depth + 1, Line)
  }
}

///|
/// Writes objects in brackets over lines, after what is already written of
/// the line that opens them, which is nested `depth` deep: `[` when one of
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
/// Writes the spaces a line starts with: two for each object it is nested in.
/// Fails past the depth a line can have.
fn indent(out : StringBuilder, depth : Int32) -> Unit raise WriteError {
  check_depth_written(depth)
  for _ in 0..<depth {
    out.write_string("  ")
  }
}

///|
/// Fails past the depth a line can have.
fn check_depth_written(depth : Int32) -> Unit raise WriteError {
  if depth > MAX_NESTING {
    raise WriteError("lines nested more than \{MAX_NESTING} deep")
  }
}

///|
/// Writes a name: as it is if it reads back as itself, and in quotes
/// otherwise. `is_plain` says which, for where the name is written.
fn write_name(
  out : StringBuilder,
  name : String,
  is_plain : (String) -> Bool,
) -> Unit {
  if is_plain(name) {
    out.write_string(name)
  } else {
    write_quoted(out, name)
  }
}
