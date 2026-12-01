// A line is kept as an array of code points, without its line break.

///|
/// The code points of a string. Half of a surrogate pair that stands alone is
/// kept as it is, a value from U+D800 to U+DFFF.
fn code_points(text : String) -> Array[Int32] {
  let n = text.length()
  let out : Array[Int32] = []
  let mut i = 0
  while i < n {
    let c = text.at(i).to_int()
    if c >= 0xD800 && c <= 0xDBFF && i + 1 < n {
      let d = text.at(i + 1).to_int()
      if d >= 0xDC00 && d <= 0xDFFF {
        out.push(0x10000 + ((c - 0xD800) << 10) + (d - 0xDC00))
        i += 2
        continue
      }
    }
    out.push(c)
    i += 1
  }
  out
}

///|
fn is_surrogate(c : Int32) -> Bool {
  c >= 0xD800 && c <= 0xDFFF
}

///|
/// Splits a string into lines. A line break is LF or CRLF; a CR that is not
/// followed by LF stays in its line. A leading U+FEFF is dropped.
fn lines_of(text : String) -> Array[Array[Int32]] {
  let all = code_points(text)
  let lines : Array[Array[Int32]] = []
  let mut cur : Array[Int32] = []
  for i, c in all {
    if i == 0 && c == 0xFEFF {
      continue
    }
    if c == 0x0A {
      lines.push(without_cr(cur))
      cur = []
    } else {
      cur.push(c)
    }
  }
  lines.push(cur)
  lines
}

///|
/// A line that an LF ended, without the CR of a CRLF.
fn without_cr(line : Array[Int32]) -> Array[Int32] {
  if line.last() is Some(0x0D) {
    line.unsafe_pop() |> ignore
  }
  line
}

///|
fn text_of(s : Array[Int32], start : Int32, end : Int32) -> String {
  let out = StringBuilder()
  for i in start..<end {
    out.write_char(s[i].unsafe_to_char())
  }
  out.to_string()
}
