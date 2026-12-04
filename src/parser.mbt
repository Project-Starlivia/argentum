// Reading follows the shape of the tree: the lines below a line are read
// with it. Nothing is kept half-built; each function returns what it has
// read.

///|
/// How deep the lines, and the values inside brackets, can be nested.
/// SPEC.md sets it, so that every parser gives the same answer.
const MAX_NESTING : Int32 = 128

///|
/// Reads the text of a file: its objects without a tab, in order, each with
/// what is nested in it.
///
/// A file without lines is an empty document.
///
/// Turning the bytes of a file into text is left to the caller: decode them as
/// UTF-8, and reject bytes that are not UTF-8 instead of replacing them.
/// A U+FEFF at the very start, the BOM, is ignored.
///
/// # Example
/// ```mbt check
/// test {
///   let document = @argentum.parse("name: Argentum\ntags: [a, b]\n- 1")
///   assert_true(
///     document
///     is [
///       { name: Some("name"), value: String("Argentum"), children: None, },
///       { name: Some("tags"), value: Objects([_, _]), children: None, },
///       { name: None, value: Number(_), children: None, },
///     ],
///   )
/// }
/// ```
pub fn parse(input : String) -> Document raise ParseError {
  let lines = Lines(input)
  read_objects(lines, 0)
}

///|
/// Reads what is nested in a line: the lines that are `depth` tabs deep.
/// `None` if no line is that deep.
fn read_nested(lines : Lines, depth : Int32) -> Array[Object]? raise ParseError {
  guard next_at(lines, depth) is Some(_) else { return None }
  Some(read_objects(lines, depth))
}

///|
/// Reads objects, for as long as the next line is `depth` tabs deep. Objects
/// and list objects can follow each other.
fn read_objects(lines : Lines, depth : Int32) -> Array[Object] raise ParseError {
  let all : Array[Object] = []
  while next_at(lines, depth) is Some(kind) {
    all.push(
      match kind {
        Object => read_object(lines)
        ListObject => read_list_object(lines)
      },
    )
  }
  all
}

///|
/// Looks at the next line that is `depth` tabs deep, and says what kind of
/// line it is. The line is not taken: it is `lines.line`. `None` when there
/// is none: at a shallower line, or at the end of the text.
///
/// The indentation of the line is checked here, and that a `-` is not alone.
fn next_at(lines : Lines, depth : Int32) -> LineKind? raise ParseError {
  guard lines.peek() else { return None }
  let l = lines.line
  // The indentation comes first: without it, nothing says where the line
  // belongs. A line can be at most one tab deeper than the line before it.
  l.check_indent(lines.last_depth + 1)
  // A shallower line belongs further up.
  if l.depth < depth {
    return None
  }
  Some(read_kind(l.text, l.depth, l.end, l.number))
}

///|
/// Fails if the line `l`, which is of kind `kind`, is not well formed up to
/// its value. A line that is in the wrong place is checked first, so that
/// what is wrong with the line itself is what is reported.
fn check_line(l : Line, kind : LineKind) -> Unit raise ParseError {
  // After `- `, anything is a value.
  if kind is Object {
    ignore(read_name(l.text, l.depth, l.end, l.number, true))
  }
}

///|
/// Takes the line that `next_at` showed, which is an object, and reads it,
/// with what is nested in it.
fn read_object(lines : Lines) -> Object raise ParseError {
  let l = lines.line
  read_named(lines, l, read_name(l.text, l.depth, l.end, l.number, true))
}

///|
/// Takes the line that `next_at` showed, which is a list object, and reads
/// it, with what is nested in it.
fn read_list_object(lines : Lines) -> Object raise ParseError {
  let l = lines.line
  read_after_dash(lines, l, after_dash(l.text, l.depth, l.end))
}

///|
/// Takes the line `l`, which is the next one, and reads what starts at
/// `l.text[at]` as what follows `- `: an object if all of it reads as one,
/// and a value otherwise. What is nested in the line is read with it.
fn read_after_dash(
  lines : Lines,
  l : Line,
  at : Int32,
) -> Object raise ParseError {
  // What follows `- ` is an object only if all of it reads as one.
  if may_be_object(l.text, at, l.end) {
    // The line number is only for the error, which is dropped.
    try read_name(l.text, at, l.end, 0, true) catch {
      _ => ()
    } noraise {
      name => return read_named(lines, l, name)
    }
  }
  lines.take(l.depth)
  let value = read_value(lines, l, at)
  let children = read_nested(lines, l.depth + 1)
  { name: None, value, children, }
}

///|
/// Takes the line `l`, which `next_at` showed, and reads it as the object
/// with the name `name`, with what is nested in it.
fn read_named(lines : Lines, l : Line, name : Name) -> Object raise ParseError {
  lines.take(l.depth)
  let { text: name, from, to, ending, value: start, } = name
  match ending {
    Bang => {
      if next_at(lines, l.depth + 1) is Some(kind) {
        let nested = lines.line
        check_line(nested, kind)
        raise fail(LineBelowBang, nested.number, l.depth + 1, nested.end)
      }
      { name: Some(name), value: null_value, children: None, }
    }
    Nested => {
      guard read_nested(lines, l.depth + 1) is Some(nested) else {
        raise fail(NothingNested(name), l.number, from, to)
      }
      { name: Some(name), value: Objects(nested), children: None, }
    }
    Value => {
      let value = read_value(lines, l, start)
      let children = read_nested(lines, l.depth + 1)
      { name: Some(name), value, children, }
    }
  }
}

///|
/// Reads the lines in the brackets that the line `opener` opens at `at`,
/// with `[` or `{`, up to the line that closes them. The lines are one tab
/// deeper than `opener`, which is taken.
///
/// Inside `{`, a line is an object. Inside `[`, a line is read as what
/// follows `- `.
fn read_brackets(
  lines : Lines,
  opener : Line,
  at : Int32,
) -> Array[Object] raise ParseError {
  let list = opener.text.unsafe_get(at) == '['
  let closer : UInt16 = if list { ']' } else { '}' }
  let depth = opener.depth + 1
  let all : Array[Object] = []
  while true {
    guard lines.peek() else {
      raise fail(BracketsNotClosed(list), opener.number, at, at + 1)
    }
    let l = lines.line
    l.check_indent(lines.last_depth + 1)
    // A shallower line belongs further up: the brackets were not closed.
    if l.depth < depth {
      raise fail(BracketsNotClosed(list), l.number, l.depth, l.end)
    }
    if l.end == l.depth + 1 && l.text.unsafe_get(l.depth) == closer {
      // The lines that follow are nested in the line that opened the
      // brackets: they can be one tab deeper than it, and no more.
      lines.take(opener.depth)
      break
    }
    all.push(
      if list {
        read_after_dash(lines, l, l.depth)
      } else {
        match read_kind(l.text, l.depth, l.end, l.number) {
          Object => read_object(lines)
          ListObject => raise fail(ListObjectInBraces, l.number, l.depth, l.end)
        }
      },
    )
  }
  all
}
