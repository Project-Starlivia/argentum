// The tree as values of JavaScript, in the shape ../src/index.ts gives:
// `{ name, value, exact, children }`, with what is not there left out.

///|
fn document_js(document : @argentum.Document) -> JsValue {
  let array = js_array()
  for object in document {
    js_push(array, object_js(object))
  }
  array
}

///|
fn object_js(object : @argentum.Object) -> JsValue {
  let made = js_object()
  if object.name is Some(name) {
    js_set(made, "name", js_string(name))
  }
  match object.value {
    String(string) => js_set(made, "value", js_string(string))
    Boolean(boolean) => js_set(made, "value", js_boolean(boolean))
    Number(Double(double)) => js_set(made, "value", js_number(double))
    // A `number` does not hold it: the nearest one, with the text beside it.
    Number(Text(text) as number) => {
      js_set(made, "value", js_number(number.to_double()))
      js_set(made, "exact", js_string(text))
    }
    Null => js_set(made, "value", js_null())
    Objects(objects) => js_set(made, "value", document_js(objects))
  }
  if object.children is Some(children) {
    js_set(made, "children", document_js(children))
  }
  made
}
