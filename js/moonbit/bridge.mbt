// What ../src/index.ts calls. A tree crosses to JavaScript and back as JSON
// text: tree_json.mbt writes it and tree_read.mbt reads it.
//
// The JSON is the tree as it is. It is not a way to turn Argentum into JSON.

///|
/// Reads `source`.
///
/// A document that is read: `{"document": [...]}`.
///
/// A document that is not: `{"error": {...}}`.
#export_name("parse")
pub fn parse(source : String) -> String {
  let result : Json = try @argentum.parse(source) catch {
    @argentum.ParseError(diagnostic) =>
      { "error": diagnostic_json(diagnostic, source) }
  } noraise {
    document => { "document": document_json(document) }
  }
  result.stringify()
}

///|
/// Writes the document that `tree` is, as JSON text.
///
/// A document that is written: `{"text": "..."}`.
///
/// A document that is not: `{"error": "..."}`.
#export_name("stringify")
pub fn stringify(tree : String) -> String {
  let json = @json.parse(tree) catch { _ => return not_written("not JSON") }
  let document = read_document(json) catch {
    BadTree(message) => return not_written(message)
  }
  let text = @argentum.stringify(document) catch {
    @argentum.WriteError(message) => return not_written(message)
  }
  let result : Json = { "text": Json::string(text) }
  result.stringify()
}

///|
fn not_written(message : String) -> String {
  let result : Json = { "error": Json::string(message) }
  result.stringify()
}

///|
/// Reads the text of a number: `number_json`, or `null` if the text does not
/// have the form of a number.
#export_name("parseNumber")
pub fn parse_number(text : String) -> String {
  optional_number_json(@argentum.Number::parse(text)).stringify()
}

///|
/// A `Double` as a number: `number_json`, or `null` for NaN and the
/// infinities.
#export_name("numberFromDouble")
pub fn number_from_double(value : Double) -> String {
  optional_number_json(@argentum.Number::from_double(value)).stringify()
}

///|
fn optional_number_json(number : @argentum.Number?) -> Json {
  match number {
    Some(number) => number_json(number)
    None => Json::null()
  }
}

///|
fn diagnostic_json(diagnostic : @argentum.Diagnostic, source : String) -> Json {
  let { code, span, message, help, } = diagnostic
  {
    "code": Json::string(code.to_string()),
    "message": Json::string(message),
    "help": match help {
      Some(help) => Json::string(help)
      None => Json::null()
    },
    "start": position_json(span.start),
    "end": position_json(span.end),
    "rendered": Json::string(diagnostic.render(source)),
  }
}

///|
fn position_json(position : @argentum.Position) -> Json {
  {
    "line": Json::number(position.line.to_double()),
    "column": Json::number(position.column.to_double()),
  }
}
