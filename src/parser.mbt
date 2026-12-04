// Reading follows the shape of the tree: the lines below a line are read
// with it. Nothing is kept half-built; each function returns what it has
// read.

///|
/// How deep the lines, and the values inside brackets, can be nested.
/// SPEC.md sets it, so that every parser gives the same answer.
const MAX_NESTING : Int32 = 128

///|
/// Reads the text of a file: its lines without a tab, in order, each with
/// what is below it.
///
/// At the top level, objects and list objects can follow each other.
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
///       Object(Value(name="name", value=Raw(String("Argentum")), children=None)),
///       Object(Value(name="tags", value=Inline(List([_, _])), children=None)),
///       ListObject(ValueObject(value=Raw(Number(_)), children=None)),
///     ],
///   )
/// }
/// ```
pub fn parse(input : String) -> Document raise ParseError {
  let lines = Lines(input)
  let document : Array[RootObject] = []
  while true {
    guard next_at(lines, 0) is Some((l, kind)) else { break }
    document.push(
      match kind {
        Object(name) => Object(read_object(lines, l, name))
        ListObject(Object(name)) =>
          ListObject(Object(read_object(lines, l, name)))
        ListObject(ValueObject(start)) =>
          ListObject(read_value_object(lines, l, start))
      },
    )
  }
  document
}

///|
/// Reads what is nested in a line: the lines that are `depth` tabs deep.
/// `None` if no line is that deep. The lines are all of one kind.
fn read_nested(lines : Lines, depth : Int32) -> Nested? raise ParseError {
  // The first line says which kind they are.
  guard next_at(lines, depth) is Some((_, first)) else { return None }
  let nested : Nested = match first {
    Object(_) => Objects(read_objects(lines, depth))
    ListObject(_) => List(read_list_objects(lines, depth))
  }
  // A line that is still this deep is of the other kind.
  if next_at(lines, depth) is Some((l, kind)) {
    raise fail(
      if kind is Object(_) {
        ObjectAmongListObjects
      } else {
        ListObjectAmongObjects
      },
      l.number,
      depth,
      l.end,
    )
  }
  Some(nested)
}

///|
/// Reads objects, for as long as the next line that deep is one.
fn read_objects(lines : Lines, depth : Int32) -> Array[Object] raise ParseError {
  let all : Array[Object] = []
  while true {
    guard next_at(lines, depth) is Some((l, Object(name))) else { break }
    all.push(read_object(lines, l, name))
  }
  all
}

///|
/// Reads list objects, for as long as the next line that deep is one.
fn read_list_objects(
  lines : Lines,
  depth : Int32,
) -> Array[ListObject] raise ParseError {
  let all : Array[ListObject] = []
  while true {
    guard next_at(lines, depth) is Some((l, ListObject(kind))) else { break }
    all.push(
      match kind {
        Object(name) => Object(read_object(lines, l, name))
        ValueObject(start) => read_value_object(lines, l, start)
      },
    )
  }
  all
}

///|
/// Looks at the next line that is `depth` tabs deep, and says what kind of
/// line it is. The line is not taken. `None` when there is none: at a
/// shallower line, or at the end of the text.
///
/// Whatever is wrong with the line itself is an error here: its indentation
/// and its kind.
fn next_at(lines : Lines, depth : Int32) -> (Line, LineKind)? raise ParseError {
  guard lines.peek() is Some(l) else { return None }
  // The indentation comes first: without it, nothing says where the line
  // belongs. A line can be at most one tab deeper than the line before it.
  l.check_indent(lines.last_depth + 1)
  // A shallower line belongs further up.
  if l.depth < depth {
    return None
  }
  // The kind of a line is read once, however often the line is looked at.
  let kind = match lines.kind {
    Some(kind) => kind
    None => {
      let kind = read_kind(l.text, depth, l.end, l.number)
      lines.kind = Some(kind)
      kind
    }
  }
  Some((l, kind))
}

///|
/// Takes the line `l`, which `next_at` showed, and reads it as an object,
/// with what is nested in it.
fn read_object(lines : Lines, l : Line, name : Name) -> Object raise ParseError {
  lines.take(l.depth)
  let { text: name, from, to, ending, } = name
  match ending {
    Bang => {
      if next_at(lines, l.depth + 1) is Some((nested, _)) {
        raise fail(LineBelowBang, nested.number, l.depth + 1, nested.end)
      }
      Value(name~, value=Raw(Null), children=None)
    }
    Nested => {
      guard read_nested(lines, l.depth + 1) is Some(value) else {
        raise fail(NothingNested(name), l.number, from, to)
      }
      Nested(name~, value~)
    }
    Value(start) => {
      let value = read_value(lines, l, start)
      let children = read_nested(lines, l.depth + 1)
      Value(name~, value~, children~)
    }
  }
}

///|
/// Takes the line `l`, which `next_at` showed, and reads it as a value
/// object, with what is nested in it. Its value starts at `l.text[start]`.
fn read_value_object(
  lines : Lines,
  l : Line,
  start : Int32,
) -> ListObject raise ParseError {
  lines.take(l.depth)
  let value = read_value(lines, l, start)
  let children = read_nested(lines, l.depth + 1)
  ValueObject(value~, children~)
}
