// The tree from the values of JavaScript that tree_js.mbt makes, or that are
// made by hand in the same shape.

///|
/// The value is not a tree.
priv suberror BadTree {
  BadTree(String)
}

///|
fn read_document(value : JsValue) -> @argentum.Document raise BadTree {
  guard js_is_array(value) else { raise BadTree("not an array of objects") }
  let objects = []
  for i in 0..<js_length(value) {
    objects.push(read_object(js_at(value, i)))
  }
  objects
}

///|
fn read_object(value : JsValue) -> @argentum.Object raise BadTree {
  guard js_typeof(value) == "object" &&
    !js_is_null(value) &&
    !js_is_array(value) else {
    raise BadTree("not an object")
  }
  let name = js_get(value, "name")
  let name = if js_is_undefined(name) {
    None
  } else if js_typeof(name) == "string" {
    Some(js_as_string(name))
  } else {
    raise BadTree("the name of an object is not a string")
  }
  let children = js_get(value, "children")
  let children = if js_is_undefined(children) {
    None
  } else {
    Some(read_document(children))
  }
  {
    name,
    value: read_value(js_get(value, "value"), js_get(value, "exact")),
    children,
  }
}

///|
fn read_value(
  value : JsValue,
  exact : JsValue,
) -> @argentum.Value raise BadTree {
  if js_is_null(value) {
    return Null
  }
  if js_is_array(value) {
    return Objects(read_document(value))
  }
  match js_typeof(value) {
    "string" => String(js_as_string(value))
    "boolean" => Boolean(js_as_bool(value))
    "number" => Number(read_number(js_as_double(value), exact))
    _ => raise BadTree("not a value")
  }
}

///|
/// The number to write. It is the one `exact` is the text of, when `value` is
/// the nearest `Double` to it. Otherwise `exact` is not looked at: it is what
/// was read, and `value` was changed since, or it is not the text of a number.
fn read_number(value : Double, exact : JsValue) -> @argentum.Number {
  if js_typeof(exact) == "string" &&
    @argentum.Number::parse(js_as_string(exact)) is Some(number) &&
    same_double(number.to_double(), value) {
    number
  } else {
    Double(value)
  }
}

///|
/// NaN is the same as NaN here.
fn same_double(a : Double, b : Double) -> Bool {
  a == b || (a.is_nan() && b.is_nan())
}
