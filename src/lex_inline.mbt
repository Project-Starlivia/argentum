// What is inside brackets, `[…]` and `{…}`: where a value ends, and what
// may follow it.

///|
/// Whether a string has `,`, `[`, `]`, `{`, or `}` in it: what a plain name
/// or value inside brackets cannot have.
fn has_bracket_or_comma(s : String) -> Bool {
  for i in 0..<s.length() {
    if s.at(i) is (',' | '[' | ']' | '{' | '}') {
      return true
    }
  }
  false
}

///|
/// The index of the first `,` or `closer` at or after `from`, or `end`:
/// where a value or a pair inside brackets ends.
fn inline_value_end(
  s : StringView,
  from : Int32,
  end : Int32,
  closer : UInt16,
) -> Int32 {
  for i = from {
    if i >= end || s[i] == ',' || s[i] == closer {
      break i
    }
    continue i + 1
  }
}

///|
/// Where the text that starts at `s[from]`, and should not be there, ends:
/// before the next `,` or `closer`, without the whitespace before that.
fn junk_end(
  s : StringView,
  from : Int32,
  end : Int32,
  closer : UInt16,
) -> Int32 {
  trim_end_at(s, from + 1, inline_value_end(s, from, end, closer))
}

///|
/// Whether a string reads back as itself without quotes inside `[…]` or
/// `{…}`.
fn is_plain_inline_value(s : String) -> Bool {
  is_plain(s) && s.at(0) != '"' && !has_bracket_or_comma(s)
}

///|
/// Fails if anything follows the brackets that open at `s[start]` and close
/// before `s[after]`: a value in brackets goes to the end of its line.
fn check_inline_ends_line(
  s : StringView,
  start : Int32,
  after : Int32,
  end : Int32,
  line : Int32,
) -> Unit raise ParseError {
  if after != end {
    let kind = if s[start] == '[' {
      TextAfterInlineList
    } else {
      TextAfterInlineObjects
    }
    raise fail(kind, line, skip_whitespace(s, after, end), end)
  }
}

///|
/// Fails if the brackets that open at `s[start]` are nested deeper than
/// brackets can be. `depth` is 1 for the outermost.
fn check_inline_depth(
  s : StringView,
  start : Int32,
  line : Int32,
  depth : Int32,
) -> Unit raise ParseError {
  if depth > MAX_NESTING {
    let kind = if s[start] == '[' {
      InlineListTooDeep
    } else {
      InlineObjectsTooDeep
    }
    raise fail(kind, line, start, start + 1)
  }
}

///|
/// How a value inside brackets is written.
priv enum InlineForm {
  /// `"…"`
  Quoted
  /// `[…]` or `{…}`
  Inline
  /// Anything else.
  Plain
}

///|
/// A value inside brackets: how it is written, and where it is. It is
/// passed around as it is, without being kept anywhere else.
#valtype
priv struct InlineValue {
  form : InlineForm
  /// Where it ends: for a quoted value, the index of its closing `"`. A
  /// value in brackets has to be read to know.
  to : Int32
  /// The index after it. For a plain value, the whitespace before the `,` or
  /// the closing bracket is between the two.
  after : Int32
}

///|
/// Says how the value that starts at `s[at]` inside brackets is written. It
/// is told by its first character alone. `closer` is the bracket that ends
/// what the value is in, `]` or `}`.
///
/// A plain value goes up to the next `,` or the closing bracket, and has no
/// bracket in it. An empty one is an error.
fn inline_value_form(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  closer : UInt16,
) -> InlineValue raise ParseError {
  if at < end && s[at] is ('[' | '{') {
    return { form: Inline, to: at, after: at, }
  }
  if at < end && s[at] == '"' {
    let close = closing_quote(s, at, end)
    if close == end {
      let kind = if closer == ']' {
        QuoteInInlineListNotClosed
      } else {
        QuoteInInlineObjectsNotClosed
      }
      raise fail(kind, line, at, end)
    }
    return { form: Quoted, to: close, after: close + 1, }
  }
  let after = for i = at {
    if i >= end {
      break i
    }
    let c = s.unsafe_get(i)
    if c == ',' || c == closer {
      break i
    }
    if c is ('[' | ']' | '{' | '}') {
      let bracket = substring(s, i, i + 1)
      let kind = if closer == ']' {
        BracketInInlineListValue(bracket)
      } else {
        BracketInInlineObjectsValue(bracket)
      }
      raise fail(kind, line, i, i + 1)
    }
    continue i + 1
  }
  let to = trim_end_at(s, at, after)
  if to == at {
    raise fail(EmptyInlineValue, line, after, after + 1)
  }
  { form: Plain, to, after, }
}

///|
/// What comes after a value or a pair inside brackets. It is passed around
/// as it is, without being kept anywhere else.
#valtype
priv struct InlineNext {
  /// Whether it is the closing bracket. If not, it is a `,`.
  closed : Bool
  /// After the closing bracket, the index after it. After a `,`, where the
  /// next value or pair starts.
  at : Int32
}

///|
/// Reads what comes after the value or the pair that ends before
/// `s.unsafe_get(after)`, inside the brackets that open at `s.unsafe_get(start)` and close with
/// `closer`. Anything but `,` or the closing bracket is an error.
fn read_inline_next(
  s : StringView,
  start : Int32,
  after : Int32,
  end : Int32,
  line : Int32,
  closer : UInt16,
) -> InlineNext raise ParseError {
  let i = skip_whitespace(s, after, end)
  if i >= end {
    let kind = if closer == ']' {
      InlineListNotClosed
    } else {
      InlineObjectsNotClosed
    }
    raise fail(kind, line, start, end)
  }
  if s.unsafe_get(i) == ',' {
    { closed: false, at: skip_whitespace(s, i + 1, end), }
  } else if s.unsafe_get(i) == closer {
    { closed: true, at: i + 1, }
  } else {
    let kind = if closer == ']' {
      JunkInInlineList
    } else {
      JunkInInlineObjects
    }
    raise fail(kind, line, i, junk_end(s, i, end, closer))
  }
}
