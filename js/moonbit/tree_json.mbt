// The tree as JSON. A value and a nested thing have a `kind`, named as
// SPEC.md names it. An object and a value object have none: an object is the
// one that has a `name`.

///|
/// The document as an array of nested things: the objects that follow each
/// other are one `nested objects`, the list objects that follow each other
/// are one `nested list`.
fn document_json(document : @argentum.Document) -> Json {
  let runs : Array[@argentum.Nested] = []
  for root in document {
    match (root, runs.last()) {
      (Object(object), Some(Objects(objects))) => objects.push(object)
      (ListObject(list_object), Some(List(list_objects))) =>
        list_objects.push(list_object)
      (Object(object), _) => runs.push(@argentum.Nested::Objects([object]))
      (ListObject(list_object), _) =>
        runs.push(@argentum.Nested::List([list_object]))
    }
  }
  Json::array(runs.map(nested_json))
}

///|
fn nested_json(nested : @argentum.Nested) -> Json {
  match nested {
    List(list_objects) =>
      {
        "kind": "nested list",
        "of": Json::array(list_objects.map(list_object_json)),
      }
    Objects(objects) =>
      { "kind": "nested objects", "of": Json::array(objects.map(object_json)) }
  }
}

///|
fn list_object_json(list_object : @argentum.ListObject) -> Json {
  match list_object {
    Object(object) => object_json(object)
    ValueObject(value~, children~) =>
      { "value": value_json(value), "children": children_json(children) }
  }
}

///|
fn object_json(object : @argentum.Object) -> Json {
  match object {
    Value(name~, value~, children~) =>
      {
        "name": Json::string(name),
        "value": value_json(value),
        "children": children_json(children),
      }
    Nested(name~, value~) =>
      {
        "name": Json::string(name),
        "value": nested_json(value),
        "children": Json::null(),
      }
  }
}

///|
fn children_json(children : @argentum.Nested?) -> Json {
  match children {
    Some(nested) => nested_json(nested)
    None => Json::null()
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
    Inline(List(values)) =>
      { "kind": "inline list", "of": Json::array(values.map(value_json)) }
    Inline(Objects(pairs)) =>
      {
        "kind": "inline objects",
        "of": Json::array(
          pairs.map(pair => {
            let json : Json = {
              "name": Json::string(pair.name),
              "value": value_json(pair.value),
            }
            json
          }),
        ),
      }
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
