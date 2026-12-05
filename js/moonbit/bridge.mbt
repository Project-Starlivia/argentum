// What ../src/index.ts calls. A tree and an error cross to JavaScript and back
// as values of JavaScript: tree_js.mbt and error_js.mbt make them, and
// tree_read.mbt and error_read.mbt read them.

///|
/// Reads `source`.
///
/// A document that is read: `{ ok: true, value: [...] }`.
///
/// A document that is not: `{ ok: false, error: {...} }`.
#export_name("parse")
pub fn parse(source : String) -> JsValue {
  try @argentum.parse(source) catch {
    @argentum.ParseError(diagnostic) => not_ok(diagnostic_js(diagnostic))
  } noraise {
    document => ok(document_js(document))
  }
}

///|
/// Writes the document that `tree` is.
///
/// A document that is written: `{ ok: true, value: "..." }`.
///
/// A tree that no text reads back as: `{ ok: false, error: { message } }`.
///
/// What is not a tree: `{ notTree: "..." }`.
#export_name("stringify")
pub fn stringify(tree : JsValue) -> JsValue {
  let document = read_document(tree) catch {
    BadTree(message) => return said("notTree", message)
  }
  try @argentum.stringify(document) catch {
    @argentum.WriteError(message) => {
      let error = js_object()
      js_set(error, "message", js_string(message))
      not_ok(error)
    }
  } noraise {
    text => ok(js_string(text))
  }
}

///|
/// Shows `error`, as `Diagnostic::render` does. `text` is the text that was
/// read. `path` is a string, or `undefined`.
///
/// An error that is shown: `{ text: "..." }`.
///
/// What is not an error: `{ notError: "..." }`.
#export_name("renderError")
pub fn render_error(error : JsValue, text : String, path : JsValue) -> JsValue {
  let diagnostic = read_diagnostic(error) catch {
    BadError(message) => return said("notError", message)
  }
  let rendered = if js_is_undefined(path) {
    diagnostic.render(text)
  } else if js_typeof(path) == "string" {
    diagnostic.render(text, path=js_as_string(path))
  } else {
    return said("notError", "the path is not a string")
  }
  said("text", rendered)
}

///|
fn ok(value : JsValue) -> JsValue {
  let result = js_object()
  js_set(result, "ok", js_boolean(true))
  js_set(result, "value", value)
  result
}

///|
fn not_ok(error : JsValue) -> JsValue {
  let result = js_object()
  js_set(result, "ok", js_boolean(false))
  js_set(result, "error", error)
  result
}

///|
/// `{ [key]: text }`.
fn said(key : String, text : String) -> JsValue {
  let result = js_object()
  js_set(result, key, js_string(text))
  result
}
