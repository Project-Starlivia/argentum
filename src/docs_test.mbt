// Every code block without a language in the documents is Argentum, and is read
// without an error. What it is read as is not checked.

///|
/// The code blocks of a Markdown file that have no language, with the line each starts on.
fn plain_code_blocks(path : String) -> Array[(Int32, String)] raise {
  let blocks : Array[(Int32, String)] = []
  let lines = @fs.read_file_to_string(path).split("\n").collect()
  let mut i = 0
  while i < lines.length() {
    let opening = lines[i].trim_end(chars=" \r")
    i += 1
    guard opening.has_prefix("```") else { continue }
    let block = StringBuilder()
    let start = i + 1
    while i < lines.length() && !lines[i].has_prefix("```") {
      block.write_view(lines[i])
      block.write_char('\n')
      i += 1
    }
    if i == lines.length() {
      fail("\{path}:\{start - 1}: the code block is not closed")
    }
    i += 1
    if opening == "```" {
      blocks.push((start, block.to_string()))
    }
  }
  blocks
}

///|
test "docs: the examples in the documents are read" {
  let failures : Array[String] = []
  for path in ["README.md", "README_JA.md", "SPEC.md"] {
    let blocks = plain_code_blocks(path)
    if blocks.is_empty() {
      failures.push("\{path}: no code blocks found")
    }
    for block in blocks {
      let (start, text) = block
      try @argentum.parse_string(text) catch {
        @argentum.ParseError(line~, message~, code~, ..) =>
          failures.push(
            "\{path}:\{start + line - 1}: \{message} (\{code})\n\{text}",
          )
      } noraise {
        _ => ()
      }
    }
  }
  report(failures)
}
