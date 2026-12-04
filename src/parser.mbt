// Reading follows the shape of the tree: the lines below a line are read
// with it. Nothing is kept half-built; each function returns what it has
// read.

///|
/// How deep the lines, and the values inside brackets, can be nested.
/// SPEC.md sets it, so that every parser gives the same answer.
const MAX_NESTING : Int32 = 128

///|
/// What can be below a line.
priv enum Below {
  Anything
  /// Below `name!`.
  NothingAfterBang
}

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
  let lines : Lines = { all: split_lines(input), at: 0, last_depth: -1, }
  let document : Array[RootObject] = []
  while true {
    guard next_at(lines, 0, Anything) is Some((l, kind)) else { break }
    lines.take(0)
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
/// Reads what is below a line: the lines that are `depth` tabs deep.
/// `None` if no line is that deep. The lines are all of one kind.
fn read_nested(
  lines : Lines,
  depth : Int32,
  below : Below,
) -> Nested? raise ParseError {
  // The first line says which kind they are.
  guard next_at(lines, depth, below) is Some((_, first)) else { return None }
  let nested : Nested = match first {
    Object(_) => Objects(read_objects(lines, depth))
    ListObject(_) => List(read_list_objects(lines, depth))
  }
  // A line that is still this deep is of the other kind.
  if next_at(lines, depth, Anything) is Some((l, kind)) {
    raise fail(
      Mixed,
      l.number,
      depth,
      l.end,
      if kind is Object(_) {
        "a line without `- ` among list objects"
      } else {
        "a list object among lines without `- `"
      },
      help="below a line, the lines all start with `- `, or none does",
    )
  }
  Some(nested)
}

///|
/// Reads objects, for as long as the next line that deep is one.
fn read_objects(lines : Lines, depth : Int32) -> Array[Object] raise ParseError {
  let all : Array[Object] = []
  while true {
    guard next_at(lines, depth, Anything) is Some((l, Object(name))) else {
      break
    }
    lines.take(depth)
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
    guard next_at(lines, depth, Anything) is Some((l, kind)) else { break }
    match kind {
      Object(_) => break
      ListObject(Object(name)) => {
        lines.take(depth)
        all.push(Object(read_object(lines, l, name)))
      }
      ListObject(ValueObject(start)) => {
        lines.take(depth)
        all.push(read_value_object(lines, l, start))
      }
    }
  }
  all
}

///|
/// Looks at the next line that is `depth` tabs deep, and says what kind of
/// line it is. The line is not taken. `None` when there is none: at a
/// shallower line, or at the end of the text.
///
/// Whatever is wrong with the line itself is an error here: its indentation,
/// its kind, and being below a line that nothing can be below.
fn next_at(
  lines : Lines,
  depth : Int32,
  below : Below,
) -> (Line, LineKind)? raise ParseError {
  guard lines.peek() is Some(l) else { return None }
  let s = l.text
  // The indentation comes first: without it, nothing says where the line
  // belongs.
  if s[l.depth] == ' ' {
    let after = for i = l.depth {
      if i < l.end && s[i] == ' ' {
        continue i + 1
      }
      break i
    }
    raise fail(
      Space,
      l.number,
      l.depth,
      after,
      "a space in the indentation",
      help="indent with tabs",
    )
  }
  let allowed = lines.last_depth + 1
  if l.depth > allowed {
    raise fail(
      TooDeep,
      l.number,
      allowed,
      l.depth,
      "\{l.depth - allowed} tab(s) too deep",
      help="a line can be at most one tab deeper than the line before it",
    )
  }
  // A shallower line belongs further up.
  if l.depth < depth {
    return None
  }
  if depth > MAX_NESTING {
    raise fail(
      TooNested,
      l.number,
      0,
      depth,
      "more than \{MAX_NESTING} tabs deep",
      help="a line can have at most \{MAX_NESTING} tabs",
    )
  }
  let kind = read_kind(s, depth, l.end, l.number)
  if below is NothingAfterBang {
    raise fail(
      AfterBang,
      l.number,
      depth,
      l.end,
      "a line below `name!`",
      help="`name!` has nothing below it; write `name:` to put lines below",
    )
  }
  Some((l, kind))
}

///|
/// Reads an object, already taken, and what is below it.
fn read_object(lines : Lines, l : Line, name : Name) -> Object raise ParseError {
  let { text: name, from, to, ending, } = name
  match ending {
    Bang => {
      read_nested(lines, l.depth + 1, NothingAfterBang) |> ignore
      Value(name~, value=Raw(Null), children=None)
    }
    Nested => {
      guard read_nested(lines, l.depth + 1, Anything) is Some(value) else {
        raise fail(
          NoNested,
          l.number,
          from,
          to,
          "`\{name}:` has nothing below it",
          help="write `\{name}!` if there is nothing",
        )
      }
      Nested(name~, value~)
    }
    Value(start) => {
      let value = read_value(lines, l, start)
      let children = read_nested(lines, l.depth + 1, Anything)
      Value(name~, value~, children~)
    }
  }
}

///|
/// Reads a value object, already taken, and what is below it.
/// Its value starts at `l.text[start]`.
fn read_value_object(
  lines : Lines,
  l : Line,
  start : Int32,
) -> ListObject raise ParseError {
  let value = read_value(lines, l, start)
  let children = read_nested(lines, l.depth + 1, Anything)
  ValueObject(value~, children~)
}
