///|
/// Reads `source` and returns the result as JSON text, for the page to show.
///
/// A document that is read:
/// `{"document": [...], "written": "..."}`. `written` is what `stringify`
/// writes for the tree; when it fails, `writeError` has the reason instead.
///
/// A document that is not: `{"error": {...}}`.
///
/// The JSON is the tree as it is, with the kind of each thing next to it. It
/// is not a way to turn Argentum into JSON.
#export_name("read")
pub fn read(source : String) -> String {
  let result : Json = try @argentum.parse(source) catch {
    @argentum.ParseError(diagnostic) =>
      { "error": diagnostic_json(diagnostic, source) }
  } noraise {
    document => {
      let tree : Json = Json::array(document.map(root_json))
      try @argentum.stringify(document) catch {
        @argentum.WriteError(message) =>
          { "document": tree, "writeError": Json::string(message) }
      } noraise {
        written => { "document": tree, "written": Json::string(written) }
      }
    }
  }
  result.stringify()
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
