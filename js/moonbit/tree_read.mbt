// The tree from the JSON that tree_json.mbt writes.

///|
/// The JSON is not a tree.
priv suberror BadTree {
  BadTree(String)
}

///|
fn read_document(json : Json) -> @argentum.Document raise BadTree {
  guard json is Array(runs) else {
    raise BadTree("the document is not an array")
  }
  let document : @argentum.Document = []
  for run in runs {
    match read_nested(run) {
      Objects(objects) =>
        for object in objects {
          document.push(Object(object))
        }
      List(list_objects) =>
        for list_object in list_objects {
          document.push(ListObject(list_object))
        }
    }
  }
  document
}

///|
fn read_nested(json : Json) -> @argentum.Nested raise BadTree {
  match json {
    { "kind": String("nested list"), "of": Array(list_objects), .. } =>
      List(list_objects.map(read_list_object))
    { "kind": String("nested objects"), "of": Array(objects), .. } =>
      Objects(objects.map(read_object))
    _ => raise BadTree("not a nested list and not nested objects")
  }
}

///|
fn read_list_object(json : Json) -> @argentum.ListObject raise BadTree {
  match json {
    { "name": _, .. } => Object(read_object(json))
    { "value": value, .. } =>
      ValueObject(value=read_value(value), children=read_children(json))
    _ => raise BadTree("a list object has no value")
  }
}

///|
fn read_object(json : Json) -> @argentum.Object raise BadTree {
  guard json is { "name": String(name), "value": value, .. } else {
    raise BadTree("an object has no name or no value")
  }
  let children = read_children(json)
  if value is { "kind": String("nested list" | "nested objects"), .. } {
    guard children is None else {
      raise BadTree(
        "an object has children, and its value is nested: the nested lines are its value",
      )
    }
    Nested(name~, value=read_nested(value))
  } else {
    Value(name~, value=read_value(value), children~)
  }
}

///|
fn read_children(json : Json) -> @argentum.Nested? raise BadTree {
  match json {
    { "children": Null, .. } => None
    { "children": children, .. } => Some(read_nested(children))
    _ => None
  }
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
    { "kind": String("inline list"), "of": Array(values), .. } =>
      Inline(List(values.map(read_value)))
    { "kind": String("inline objects"), "of": Array(pairs), .. } =>
      Inline(Objects(pairs.map(read_pair)))
    _ => raise BadTree("not a value")
  }
}

///|
fn read_pair(json : Json) -> @argentum.InlinePair raise BadTree {
  guard json is { "name": String(name), "value": value, .. } else {
    raise BadTree("a pair has no name or no value")
  }
  { name, value: read_value(value), }
}
