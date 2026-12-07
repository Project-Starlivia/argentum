// An error from the value of JavaScript that error_js.mbt makes, or that is
// made by hand in the same shape. `line` is not read: it is the line of the
// start of `span`.

///|
/// The value is not an error.
priv suberror BadError {
  BadError(String)
}

///|
/// Every code. A code is read by looking for the one that is written so.
let codes : Array[@argentum.ErrorCode] = [
  AfterBang,
  BadChar,
  EmptyListObject,
  IndentLimit,
  IndentUnmatched,
  InlineBracket,
  InlineEmpty,
  InlineJunk,
  InlineLimit,
  NestedAfterBang,
  NestedNone,
  NoSpace,
  NotAnObject,
  QuoteBare,
  QuoteEscape,
  QuoteIndent,
  QuoteUnclosed,
]

///|
fn read_diagnostic(value : JsValue) -> @argentum.Diagnostic raise BadError {
  guard is_object(value) else { raise BadError("not an error") }
  let help = js_get(value, "help")
  let help = if js_is_undefined(help) {
    None
  } else {
    Some(read_string(help, "the help of an error is not a string"))
  }
  let span = js_get(value, "span")
  guard is_object(span) else {
    raise BadError("the span of an error is not an object")
  }
  {
    code: read_code(js_get(value, "code")),
    span: {
      start: read_position(js_get(span, "start")),
      end: read_position(js_get(span, "end")),
    },
    message: read_string(
      js_get(value, "message"),
      "the message of an error is not a string",
    ),
    help,
  }
}

///|
fn read_code(value : JsValue) -> @argentum.ErrorCode raise BadError {
  let written = read_string(value, "the code of an error is not a string")
  for code in codes {
    if code.to_string() == written {
      return code
    }
  }
  raise BadError("the code of an error is not a code")
}

///|
fn read_position(value : JsValue) -> @argentum.Position raise BadError {
  guard is_object(value) else {
    raise BadError("a position of an error is not an object")
  }
  {
    line: read_count(js_get(value, "line")),
    column: read_count(js_get(value, "column")),
  }
}

///|
/// A line or a column: a whole number, from 1.
fn read_count(value : JsValue) -> Int32 raise BadError {
  guard js_typeof(value) == "number" else {
    raise BadError("a line or a column of an error is not a number")
  }
  let double = js_as_double(value)
  guard double >= 1 && double <= 2147483647 && double == double.floor() else {
    raise BadError(
      "a line or a column of an error is not a whole number from 1",
    )
  }
  double.to_int()
}

///|
fn read_string(value : JsValue, otherwise : String) -> String raise BadError {
  guard js_typeof(value) == "string" else { raise BadError(otherwise) }
  js_as_string(value)
}

///|
fn is_object(value : JsValue) -> Bool {
  js_typeof(value) == "object" && !js_is_null(value) && !js_is_array(value)
}
