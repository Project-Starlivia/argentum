// The tree as JSON. A value has a `kind`. An object has none: it is
// `{"name": …, "value": …, "children": …}`, with null for a name or for
// children that are not there.

///|
fn document_json(document : @argentum.Document) -> Json {
  Json::array(document.map(object_json))
}

///|
fn object_json(object : @argentum.Object) -> Json {
  {
    "name": match object.name {
      Some(name) => Json::string(name)
      None => Json::null()
    },
    "value": value_json(object.value),
    "children": match object.children {
      Some(children) => document_json(children)
      None => Json::null()
    },
  }
}

///|
fn value_json(value : @argentum.Value) -> Json {
  match value {
    Raw(String(string)) => { "kind": "string", "value": Json::string(string) }
    Raw(Boolean(boolean)) =>
      { "kind": "boolean", "value": Json::boolean(boolean) }
    Raw(Number(number)) => number_json(number)
    Raw(Null) => { "kind": "null" }
    Objects(objects) => { "kind": "objects", "of": document_json(objects) }
  }
}

///|
/// A number goes as its text: JSON cannot hold every number. `double` says
/// whether a `Double` holds it.
fn number_json(number : @argentum.Number) -> Json {
  {
    "kind": "number",
    "value": Json::string(number.to_string()),
    "double": Json::boolean(number is Double(_)),
  }
}
