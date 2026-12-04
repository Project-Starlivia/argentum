// The value of a line: what is written after `name: ` or `- `.

///|
/// Reads the value that starts at `l.text[start]` and goes to the end of the
/// line. A multi-line value goes on over the next lines, which are taken.
fn read_value(lines : Lines, l : Line, start : Int32) -> Value raise ParseError {
  let s = l.text
  let first = s[start]
  let last = s[l.end - 1]
  if first == '"' && l.end - start == 1 {
    Raw(String(read_multiline(lines, l, start)))
  } else if first == '"' && last == '"' {
    Raw(String(unescape(s, start + 1, l.end - 1, l.number, true)))
  } else if (first == '[' && last == ']') || (first == '{' && last == '}') {
    let (inline, after) = read_inline(s, start, l.end, l.number, 1)
    if after != l.end {
      let rest = skip_whitespace(s, after, l.end)
      raise fail(
        ListBracket,
        l.number,
        rest,
        l.end,
        if first == '[' {
          "text after the value list"
        } else {
          "text after the inline nodes"
        },
        help=if first == '[' {
          "quote the value if it is not a list"
        } else {
          "quote the value if it is not inline nodes"
        },
      )
    }
    Inline(inline)
  } else {
    Raw(read_plain(substring(s, start, l.end)))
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
