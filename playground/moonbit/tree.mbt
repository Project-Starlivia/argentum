// The tree as JSON. Every thing has a `kind`, named as SPEC.md names it.

///|
fn root_json(root : @argentum.RootObject) -> Json {
  match root {
    Object(object) => object_json(object, list=false)
    ListObject(list_object) => list_object_json(list_object)
  }
}

///|
fn list_object_json(list_object : @argentum.ListObject) -> Json {
  match list_object {
    Object(object) => object_json(object, list=true)
    ValueObject(value~, children~) =>
      {
        "kind": "value object",
        "value": value_json(value),
        "children": children_json(children),
      }
  }
}

///|
/// `list` is true for an object written after `- `.
fn object_json(object : @argentum.Object, list~ : Bool) -> Json {
  match object {
    Value(name~, value~, children~) =>
      {
        "kind": "object",
        "list": Json::boolean(list),
        "name": Json::string(name),
        "value": value_json(value),
        "children": children_json(children),
      }
    Nested(name~, value~) =>
      {
        "kind": "object",
        "list": Json::boolean(list),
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
fn nested_json(nested : @argentum.Nested) -> Json {
  match nested {
    List(list_objects) =>
      {
        "kind": "nested list",
        "of": Json::array(list_objects.map(list_object_json)),
      }
    Objects(objects) =>
      {
        "kind": "nested objects",
        "of": Json::array(
          objects.map(object => object_json(object, list=false)),
        ),
      }
  }
}

///|
fn value_json(value : @argentum.Value) -> Json {
  match value {
    Raw(String(string)) => { "kind": "string", "value": Json::string(string) }
    Raw(Boolean(boolean)) =>
      { "kind": "boolean", "value": Json::boolean(boolean) }
    // A number goes as its text: JSON cannot hold every number.
    Raw(Number(number)) =>
      { "kind": "number", "value": Json::string(number.to_string()) }
    Raw(Null) => { "kind": "null" }
    Inline(List(values)) =>
      { "kind": "inline list", "of": Json::array(values.map(value_json)) }
    Inline(Objects(pairs)) =>
      {
        "kind": "inline objects",
        "of": Json::array(
          pairs.map(pair => {
            let json : Json = {
              "kind": "pair",
              "name": Json::string(pair.name),
              "value": value_json(pair.value),
            }
            json
          }),
        ),
      }
  }
}
