// An object: its name, and the `:` or `!` after it.

///|
/// The name of an object, and what follows it on the line. It is passed
/// around as it is, without being kept anywhere else.
#valtype
priv struct Name {
  /// Empty for a plain name that was not asked for as a string of its own.
  text : String
  /// Where the name and its `:` or `!` are in the line, to point at them.
  from : Int32
  to : Int32
  ending : Ending
  /// Where the value starts in the line, after `name: `. The end of the
  /// line when no value is on it.
  value : Int32
}

///|
/// What follows a name.
priv enum Ending {
  /// `name!`
  Bang
  /// `name:` and nothing more on the line: the value is nested.
  Nested
  /// `name: …`
  Value
}

///|
/// Reads `name: value`, `name:`, or `name!`, which starts at `s[at]`, up to
/// where the value starts. The name is plain or quoted. Fails if
/// `s[at:end]` is not one of the three.
///
/// `copy` says whether a plain name is wanted as a string of its own. If
/// not, `text` is empty for it, and `Name::plain_end` says where it ends.
fn read_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  copy : Bool,
) -> Name raise ParseError {
  if s[at] == '"' {
    read_quoted_name(s, at, end, line)
  } else {
    read_plain_name(s, at, end, line, copy)
  }
}

///|
/// Where the plain name of the line `s` ends: before its `:` or `!`, and
/// the whitespace before that.
fn Name::plain_end(self : Name, s : StringView) -> Int32 {
  trim_end_at(s, self.from, self.to - 1)
}

///|
/// Reads a line that starts with a quoted name. Only whitespace can be
/// between the closing `"` and the `:` or `!`.
fn read_quoted_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> Name raise ParseError {
  let close = closing_quote(s, at, end)
  if close == end {
    raise fail(NameNotClosed, line, at, end)
  }
  let text = unescape(s, at + 1, close, line, true)
  let mark = skip_whitespace(s, close + 1, end)
  if mark == end {
    raise fail(NoColonOrBang, line, at, close + 1)
  }
  let ending : Ending = match s[mark] {
    '!' => {
      if mark + 1 != end {
        let rest = skip_whitespace(s, mark + 1, end)
        raise fail(TextAfterBang, line, rest, end)
      }
      Bang
    }
    ':' =>
      if mark + 1 == end {
        Nested
      } else if is_whitespace(s[mark + 1]) {
        Value
      } else {
        raise fail(NoSpaceAfterColon, line, mark + 1, mark + 2)
      }
    _ => raise fail(NoColonOrBangAfterQuoted, line, mark, mark + 1)
  }
  let value = skip_whitespace(s, mark + 1, end)
  { text, from: at, to: mark + 1, ending, value, }
}

///|
/// Reads a line that starts with a plain name. The name ends at the first
/// `:` that whitespace or the end of the line follows. Without such a `:`,
/// it ends at a `!` at the end of the line.
fn read_plain_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  copy : Bool,
) -> Name raise ParseError {
  let mark = plain_name_mark(s, at, end)
  if mark == end {
    raise no_ending(s, at, end, line)
  }
  // Whitespace between the name and its `:` or `!` is not in the name.
  let name_to = name_end(s, at, mark, line)
  if s[at] == '[' || s[at] == '{' {
    raise fail(NameStartsWith(substring(s, at, at + 1)), line, at, at + 1)
  }
  check_no_whitespace(s, at, name_to, line)
  let ending : Ending = if s[mark] == '!' {
    Bang
  } else if mark + 1 == end {
    Nested
  } else {
    Value
  }
  {
    text: if copy {
      substring(s, at, name_to)
    } else {
      ""
    },
    from: at,
    to: mark + 1,
    ending,
    value: skip_whitespace(s, mark + 1, end),
  }
}

///|
/// Where the `:` or `!` of the plain name that starts at `s[at]` is: the
/// first `:` that whitespace or the end of the line follows, or without
/// such a `:`, a `!` at the end of the line. `end` when no name ends in
/// `s[at:end]`, which is not empty.
fn plain_name_mark(s : StringView, at : Int32, end : Int32) -> Int32 {
  for i in at..<end {
    if s.unsafe_get(i) == ':' &&
      (i + 1 == end || is_whitespace(s.unsafe_get(i + 1))) {
      return i
    }
  }
  if s.unsafe_get(end - 1) == '!' {
    end - 1
  } else {
    end
  }
}

///|
/// Where the plain name that starts at `s[at]` ends, when its `:` or `!` is
/// at `s[mark]`: the whitespace between them is not in the name. Fails if
/// nothing is left.
fn name_end(
  s : StringView,
  at : Int32,
  mark : Int32,
  line : Int32,
) -> Int32 raise ParseError {
  let to = trim_end_at(s, at, mark)
  if to == at {
    raise fail(NoNameBefore(substring(s, mark, mark + 1)), line, mark, mark + 1)
  }
  to
}

///|
/// Fails if the plain name `s[at:to]` has whitespace in it.
fn check_no_whitespace(
  s : StringView,
  at : Int32,
  to : Int32,
  line : Int32,
) -> Unit raise ParseError {
  for i in at..<to {
    if is_whitespace(s.unsafe_get(i)) {
      raise fail(WhitespaceInName, line, i, skip_whitespace(s, i, to))
    }
  }
}

///|
/// The error for `s[at:end]`, which does not start with `"` and where no
/// name ends: it has no `:` that whitespace or the end of the line follows,
/// and no `!` at the end. What it is closest to says which error it is.
fn no_ending(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> ParseError {
  if s[at] == '-' {
    return fail(NoSpaceAfterDash, line, at + 1, at + 2)
  }
  for i in at..<end {
    if s[i] == ':' {
      return fail(NoSpaceAfterColon, line, i + 1, i + 2)
    }
  }
  for i in at..<end {
    if s[i] == '!' && is_whitespace(s[i + 1]) {
      return fail(TextAfterBang, line, skip_whitespace(s, i + 1, end), end)
    }
  }
  fail(NoColonOrBang, line, at, end)
}

///|
/// Whether `s[at:end]` is exactly an object: `name: value`, `name:`, or
/// `name!`. Anything else is a value after `- `. A quoted name that is not
/// well formed is not a name either.
fn is_object(s : StringView, at : Int32, end : Int32) -> Bool {
  // The line number is only for the error, which is dropped.
  try read_name(s, at, end, 0, false) catch {
    _ => false
  } noraise {
    _ => true
  }
}

///|
/// Whether a name reads back as itself without quotes: it is not empty, has
/// no whitespace and nothing that cannot be written directly, and does not
/// start like something else, a quoted name, a comment, `[`, or `{`.
fn is_plain_name(name : String) -> Bool {
  let n = name.length()
  if n == 0 {
    return false
  }
  let first = name.at(0)
  if first is ('"' | '#' | '[' | '{') {
    return false
  }
  for i in 0..<n {
    if is_whitespace(name.at(i)) || is_unwritable(name.at(i)) {
      return false
    }
  }
  true
}
