// What ../src/index.ts calls. A tree crosses to JavaScript and back as values
// of JavaScript: tree_js.mbt makes them and tree_read.mbt reads them.

///|
/// Reads `source`.
///
/// A document that is read: `{ document: [...] }`.
///
/// A document that is not: `{ error: {...} }`.
#export_name("parse")
pub fn parse(source : String) -> JsValue {
  let result = js_object()
  try @argentum.parse(source) catch {
    @argentum.ParseError(diagnostic) =>
      js_set(result, "error", diagnostic_js(diagnostic, source))
  } noraise {
    document => js_set(result, "document", document_js(document))
  }
  result
}

///|
/// Writes the document that `tree` is.
///
/// A document that is written: `{ text: "..." }`.
///
/// A tree that no text reads back as: `{ error: "..." }`.
///
/// What is not a tree: `{ notTree: "..." }`.
#export_name("stringify")
pub fn stringify(tree : JsValue) -> JsValue {
  let result = js_object()
  let document = read_document(tree) catch {
    BadTree(message) => {
      js_set(result, "notTree", js_string(message))
      return result
    }
  }
  try @argentum.stringify(document) catch {
    @argentum.WriteError(message) => js_set(result, "error", js_string(message))
  } noraise {
    text => js_set(result, "text", js_string(text))
  }
  result
}

///|
fn diagnostic_js(diagnostic : @argentum.Diagnostic, source : String) -> JsValue {
  let { code, span, message, help, } = diagnostic
  let made = js_object()
  js_set(made, "code", js_string(code.to_string()))
  js_set(made, "message", js_string(message))
  if help is Some(help) {
    js_set(made, "help", js_string(help))
  }
  js_set(made, "start", position_js(span.start))
  js_set(made, "end", position_js(span.end))
  js_set(made, "rendered", js_string(diagnostic.render(source)))
  made
}

///|
fn position_js(position : @argentum.Position) -> JsValue {
  let made = js_object()
  js_set(made, "line", js_number(position.line.to_double()))
  js_set(made, "column", js_number(position.column.to_double()))
  made
}
