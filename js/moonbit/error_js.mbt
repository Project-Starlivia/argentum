// An error as a value of JavaScript, in the shape ../src/index.ts gives:
// `{ code, span, message, help, line }`, with a `help` that is not there left
// out.

///|
fn diagnostic_js(diagnostic : @argentum.Diagnostic) -> JsValue {
  let { code, span, message, help, } = diagnostic
  let made = js_object()
  js_set(made, "code", js_string(code.to_string()))
  let made_span = js_object()
  js_set(made_span, "start", position_js(span.start))
  js_set(made_span, "end", position_js(span.end))
  js_set(made, "span", made_span)
  js_set(made, "message", js_string(message))
  if help is Some(help) {
    js_set(made, "help", js_string(help))
  }
  js_set(made, "line", js_number(diagnostic.line().to_double()))
  made
}

///|
fn position_js(position : @argentum.Position) -> JsValue {
  let made = js_object()
  js_set(made, "line", js_number(position.line.to_double()))
  js_set(made, "column", js_number(position.column.to_double()))
  made
}
