// Reading follows the shape of the tree: a block is read line by line, and a
// line is read with the block below it. Nothing is kept half-built; each
// function returns what it has read.

///|
/// How deep the lines, and the lists inside a value list, can be nested.
/// SPEC.md sets it, so that every parser gives the same answer.
const MAX_NESTING : Int32 = 128

///|
/// The lines of a text, and how far they have been read.
priv struct Lines {
  all : Array[StringView]
  /// The index of the next line to read.
  mut at : Int32
  /// How many tabs the last line with a name or list item had: a line can be
  /// at most one deeper. -1 before the first line.
  mut last_depth : Int32
}

///|
/// One line, measured.
priv struct Line {
  text : StringView
  /// Counted from 1.
  number : Int32
  /// Where its content ends: trailing whitespace is ignored.
  end : Int32
  /// How many tabs it starts with.
  depth : Int32
}

///|
/// What can be below a line.
priv enum Below {
  Anything
  /// Below `name!`.
  NothingAfterBang
  /// Below a line written with a value list.
  NothingAfterList
}

///|
/// What is written to the right of a name, or of `- `.
priv enum Right {
  Text(String)
  List(Array[Inline])
}

///|
/// Reads the text of a file.
///
/// Turning the bytes of a file into text is left to the caller: decode them as
/// UTF-8, and reject bytes that are not UTF-8 instead of replacing them.
/// A U+FEFF at the very start, the BOM, is ignored.
pub fn parse(input : String) -> Block raise ParseError {
  let lines : Lines = { all: split_lines(input), at: 0, last_depth: -1, }
  match read_block(lines, 0, Anything) {
    Some(block) => block
    None => Named([])
  }
}

///|
/// Reads the lines that are `depth` tabs deep, until a shallower line or the
/// end of the text. `None` if there is no such line.
fn read_block(
  lines : Lines,
  depth : Int32,
  below : Below,
) -> Block? raise ParseError {
  // What has been read so far. It is named lines or a list, never both.
  let mut block : Block? = None
  while true {
    guard lines.peek() is Some(l) else { break }
    let s = l.text
    // The indentation of the line comes first: without it, nothing says
    // where the line belongs.
    if s[l.depth] == ' ' {
      let mut after = l.depth
      while after < l.end && s[after] == ' ' {
        after += 1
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
    // A shallower line belongs to a block further up, which goes on with it.
    if l.depth < depth {
      break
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
    match below {
      Anything => ()
      NothingAfterBang =>
        raise fail(
          AfterBang,
          l.number,
          depth,
          l.end,
          "a line below `name!`",
          help="`name!` has nothing below it; write `name:` to put lines below",
        )
      NothingAfterList =>
        raise fail(
          ChildOfList,
          l.number,
          depth,
          l.end,
          "a line below a value list",
          help="a line written with a value list has nothing below it",
        )
    }
    // The first line decides which kind of block this is. The others agree.
    match (block, kind) {
      (Some(Named(_)), NamedListItem(_) | UnnamedListItem(_)) =>
        raise fail(
          Mixed,
          l.number,
          depth,
          l.end,
          "a list item among lines without `- `",
          help="the lines of one block all start with `- `, or none does",
        )
      (Some(List(_)), Named(_)) =>
        raise fail(
          Mixed,
          l.number,
          depth,
          l.end,
          "a line without `- ` among list items",
          help="the lines of one block all start with `- `, or none does",
        )
      _ => ()
    }
    // The line is this block's. Take it, and read it with what is below it.
    lines.at += 1
    lines.last_depth = depth
    block = match kind {
      Named(form) => with_named(block, read_named(lines, l, form))
      NamedListItem(form) =>
        with_item(block, ListItem::Named(read_named(lines, l, form)))
      UnnamedListItem(start) => with_item(block, read_unnamed(lines, l, start))
    }
  }
  block
}

///|
/// The block with one more named line. It starts the block if there is none.
fn with_named(block : Block?, named : Named) -> Block? {
  match block {
    Some(Named(all)) => {
      all.push(named)
      block
    }
    _ => Some(Named([named]))
  }
}

///|
/// The block with one more list item. It starts the block if there is none.
fn with_item(block : Block?, item : ListItem) -> Block? {
  match block {
    Some(List(all)) => {
      all.push(item)
      block
    }
    _ => Some(List([item]))
  }
}

///|
/// Reads a line with a name, already taken, and the block below it.
fn read_named(
  lines : Lines,
  l : Line,
  form : NamedForm,
) -> Named raise ParseError {
  let name = form.name
  let line = l.number
  match form.ending {
    Bang => {
      read_block(lines, l.depth + 1, NothingAfterBang) |> ignore
      Flag(name~, line~)
    }
    Colon => {
      guard read_block(lines, l.depth + 1, Anything) is Some(block) else {
        raise fail(
          NoChildren,
          line,
          form.from,
          form.to,
          "`\{name}:` has nothing below it",
          help="write `\{name}!` if there is nothing",
        )
      }
      Section(name~, block~, line~)
    }
    ColonValue(start) =>
      match read_right(lines, l, start) {
        Text(value) => {
          let block = read_block(lines, l.depth + 1, Anything)
          Pair(name~, value~, block~, line~)
        }
        List(items) => {
          read_block(lines, l.depth + 1, NothingAfterList) |> ignore
          InlineList(name~, items~, line~)
        }
      }
  }
}

///|
/// Reads a list item without a name, already taken, and the block below it.
/// Its value starts at `l.text[start]`.
fn read_unnamed(
  lines : Lines,
  l : Line,
  start : Int32,
) -> ListItem raise ParseError {
  let line = l.number
  match read_right(lines, l, start) {
    Text(value) => {
      let block = read_block(lines, l.depth + 1, Anything)
      ListItem::Unnamed(value, block~, line~)
    }
    List(items) => {
      read_block(lines, l.depth + 1, NothingAfterList) |> ignore
      ListItem::InlineList(items, line~)
    }
  }
}

///|
/// Reads what starts at `l.text[start]`: a value, or a value list. A
/// multi-line value goes on over the next lines, which are taken.
fn read_right(lines : Lines, l : Line, start : Int32) -> Right raise ParseError {
  let s = l.text
  let first = s[start]
  let last = s[l.end - 1]
  if first == '"' && l.end - start == 1 {
    Text(read_multiline(lines, l, start))
  } else if first == '"' && last == '"' {
    Text(unescape(s, start + 1, l.end - 1, l.number, true))
  } else if first == '[' && last == ']' {
    let (after, list) = read_list(s, start, l.end, l.number)
    if after != l.end {
      let mut rest = after
      while is_whitespace(s[rest]) {
        rest += 1
      }
      raise fail(
        ListBracket,
        l.number,
        rest,
        l.end,
        "text after the value list",
        help="quote the value if it is not a list",
      )
    }
    List(list)
  } else {
    Text(substring(s, start, l.end))
  }
}

///|
/// Reads the lines of a multi-line value, up to the line that closes it.
/// `opener` is the line with the opening `"`, which is at `at`.
///
/// Nothing in between is a blank line, a comment, or a line with a name:
/// every line is a line of the value.
fn read_multiline(
  lines : Lines,
  opener : Line,
  at : Int32,
) -> String raise ParseError {
  let value : Array[String] = []
  let start = opener.depth + 1
  while true {
    guard lines.next() is Some(l) else {
      raise fail(
        UnclosedQuote,
        opener.number,
        at,
        at + 1,
        "the multi-line value is not closed",
        help="close it with a line of only `\"`, one tab deeper than this line",
      )
    }
    if l.end == 0 {
      value.push("")
      continue
    }
    if l.depth < start {
      raise fail(
        UnclosedQuote,
        l.number,
        l.depth,
        l.end,
        "the multi-line value is not closed",
        help="its lines are at least \{start} tab(s) deep, and it ends with a line of only `\"`",
      )
    }
    if l.end == start + 1 && l.text[start] == '"' {
      break
    }
    value.push(unescape(l.text, start, l.end, l.number, false))
  }
  value.join("\n")
}

///|
/// Takes the next line, whatever it is. `None` at the end of the text.
fn Lines::next(self : Lines) -> Line? raise ParseError {
  guard self.at < self.all.length() else { return None }
  let text = self.all[self.at]
  let number = self.at + 1
  self.at += 1
  check_chars(text, number)
  let end = content_end(text)
  Some({ text, number, end, depth: leading_tabs(text, end), })
}

///|
/// Looks at the next line that is not blank and not a comment, without
/// taking it. The blank lines and comments before it are passed over.
fn Lines::peek(self : Lines) -> Line? raise ParseError {
  while true {
    let before = self.at
    guard self.next() is Some(line) else { return None }
    if line.end > 0 && line.text[line.depth] != '#' {
      self.at = before
      return Some(line)
    }
  }
  None
}
