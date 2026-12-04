// The tree from the JSON that tree_json.mbt writes.

///|
/// The JSON is not a tree.
priv suberror BadTree {
  BadTree(String)
}

///|
fn read_document(json : Json) -> @argentum.Document raise BadTree {
  guard json is Array(objects) else { raise BadTree("not an array of objects") }
  objects.map(read_object)
}

///|
fn read_object(json : Json) -> @argentum.Object raise BadTree {
  guard json is { "value": value, .. } else {
    raise BadTree("an object has no value")
  }
  let name = match json {
    { "name": String(name), .. } => Some(name)
    { "name": Null, .. } => None
    { "name": _, .. } => raise BadTree("the name of an object is not a string")
    _ => None
  }
  let children = match json {
    { "children": Null, .. } => None
    { "children": children, .. } => Some(read_document(children))
    _ => None
  }
  { name, value: read_value(value), children, }
}

///|
fn read_value(json : Json) -> @argentum.Value raise BadTree {
  match json {
    { "kind": String("string"), "value": String(string), .. } =>
      Raw(String(string))
    { "kind": String("boolean"), "value": True, .. } => Raw(Boolean(true))
    { "kind": String("boolean"), "value": False, .. } => Raw(Boolean(false))
    { "kind": String("number"), "value": String(text), .. } =>
      match @argentum.Number::parse(text) {
        Some(number) => Raw(Number(number))
        None => raise BadTree("not the text of a number: \{text}")
      }
    { "kind": String("null"), .. } => Raw(Null)
    { "kind": String("objects"), "of": objects, .. } =>
      Objects(read_document(objects))
    _ => raise BadTree("not a value")
  }
}
