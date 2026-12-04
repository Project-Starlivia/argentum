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
/// How a value inside brackets is written, and where it is.
priv enum InlineValueForm {
  /// `[…]` or `{…}`
  Inline
  /// `"…"`: the index of the closing `"`.
  Quoted(Int32)
  /// Anything else: where it ends without the whitespace after it, and the
  /// index of the `,` or the closing bracket after it.
  Plain(to~ : Int32, after~ : Int32)
}

///|
/// Says how the value that starts at `s[at]` is written. `closer` is the
/// bracket that ends what the value is in, `]` or `}`.
///
/// A plain value goes up to the next `,` or the closing bracket, and has no
/// bracket in it. An empty one is an error.
fn read_inline_value_form(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  closer : UInt16,
) -> InlineValueForm raise ParseError {
  if at < end && s[at] is ('[' | '{') {
    return Inline
  }
  if at < end && s[at] == '"' {
    guard closing_quote(s, at, end) is Some(close) else {
      let kind = if closer == ']' {
        QuoteInInlineListNotClosed
      } else {
        QuoteInInlineObjectsNotClosed
      }
      raise fail(kind, line, at, end)
    }
    return Quoted(close)
  }
  let after = for i = at {
    if i >= end || s[i] == ',' || s[i] == closer {
      break i
    }
    if s[i] is ('[' | ']' | '{' | '}') {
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
  Plain(to~, after~)
}

///|
/// What comes after a value or a pair inside brackets.
priv enum InlineNext {
  /// `,`: where the next value or pair starts.
  Another(Int32)
  /// The closing bracket: the index after it.
  Closed(Int32)
}

///|
/// Reads what comes after the value or the pair that ends before
/// `s[after]`, inside the brackets that open at `s[start]` and close with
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
  if s[i] == ',' {
    Another(skip_whitespace(s, i + 1, end))
  } else if s[i] == closer {
    Closed(i + 1)
  } else {
    let kind = if closer == ']' {
      JunkInInlineList
    } else {
      JunkInInlineObjects
    }
    raise fail(kind, line, i, junk_end(s, i, end, closer))
  }
}
