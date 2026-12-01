// A page to read the cases on: the name and the input of every case in
// tests/. `moon test --update` writes it again after the cases change.

///|
test "cases: the list of the cases is up to date" (t : @test.Test) {
  for dir in ["valid", "invalid"] {
    t.writeln("# \{dir}")
    t.writeln("")
    for name in case_names(dir) {
      t.writeln("## \{name}")
      t.writeln("")
      t.writeln("```text")
      t.writeln(shown(read("tests/\{dir}/\{name}/input.ag")))
      t.writeln("```")
      t.writeln("")
    }
  }
  t.snapshot(filename="CASES.md")
}

///|
/// The text, with the characters that are not printed written as `[U+…]`.
fn shown(text : String) -> String {
  let out = StringBuilder()
  for c in text {
    let code = c.to_int()
    if (code < 0x20 && c != '\n' && c != '\t') || code == 0x7F || code == 0xFEFF {
      let hex = code.to_string(radix=16).to_upper().pad_start(4, '0')
      out.write_string("[U+\{hex}]")
    } else {
      out.write_char(c)
    }
  }
  out.to_string()
}
