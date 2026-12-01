// A line is kept as an array of Unicode scalar values, without its line break.

///|
/// `before` is how many characters of the line come before the bad one.
fn bad_utf8(line : Int32, before : Int32) -> ParseError {
  fail(BadUtf8, line, before, before + 1, "invalid UTF-8")
}

///|
/// Splits UTF-8 bytes into lines at LF. A leading BOM is dropped.
fn decode_bytes(bytes : Bytes) -> Array[Array[Int32]] raise ParseError {
  let n = bytes.length()
  let lines : Array[Array[Int32]] = []
  let mut cur : Array[Int32] = []
  let mut i = 0
  if n >= 3 &&
    bytes[0].to_int() == 0xEF &&
    bytes[1].to_int() == 0xBB &&
    bytes[2].to_int() == 0xBF {
    i = 3
  }
  while i < n {
    let b = bytes[i].to_int()
    if b == 0x0A {
      lines.push(cur)
      cur = []
      i += 1
      continue
    }
    if b < 0x80 {
      cur.push(b)
      i += 1
      continue
    }
    let line = lines.length() + 1
    // (continuation bytes, smallest code point, bits of the first byte)
    let (more, least, first) = if b >= 0xC2 && b <= 0xDF {
      (1, 0x80, b & 0x1F)
    } else if b >= 0xE0 && b <= 0xEF {
      (2, 0x800, b & 0x0F)
    } else if b >= 0xF0 && b <= 0xF4 {
      (3, 0x10000, b & 0x07)
    } else {
      raise bad_utf8(line, cur.length())
    }
    if i + more >= n {
      raise bad_utf8(line, cur.length())
    }
    let mut c = first
    for k = 1; k <= more; k = k + 1 {
      let t = bytes[i + k].to_int()
      if (t & 0xC0) != 0x80 {
        raise bad_utf8(line, cur.length())
      }
      c = (c << 6) | (t & 0x3F)
    }
    if c < least || c > 0x10FFFF || (c >= 0xD800 && c <= 0xDFFF) {
      raise bad_utf8(line, cur.length())
    }
    cur.push(c)
    i += more + 1
  }
  lines.push(cur)
  lines
}

///|
/// The Unicode scalar values of a string, or the index of a lone surrogate.
fn scalars(text : String) -> Result[Array[Int32], Int32] {
  let n = text.length()
  let out : Array[Int32] = []
  let mut i = 0
  while i < n {
    let c = text.at(i).to_int()
    if c >= 0xD800 && c <= 0xDFFF {
      if c <= 0xDBFF && i + 1 < n {
        let d = text.at(i + 1).to_int()
        if d >= 0xDC00 && d <= 0xDFFF {
          out.push(0x10000 + ((c - 0xD800) << 10) + (d - 0xDC00))
          i += 2
          continue
        }
      }
      return Err(i)
    }
    out.push(c)
    i += 1
  }
  Ok(out)
}

///|
/// Splits a string into lines at LF. A leading U+FEFF is dropped.
/// A lone surrogate cannot be written in UTF-8, so it is the same error.
fn decode_string(text : String) -> Array[Array[Int32]] raise ParseError {
  let all = match scalars(text) {
    Ok(all) => all
    Err(at) => {
      let mut line = 1
      let mut before = 0
      for i = 0; i < at; i = i + 1 {
        let c = text.at(i).to_int()
        if c == 0x0A {
          line += 1
          before = 0
        } else if (c >= 0xDC00 && c <= 0xDFFF) || (i == 0 && c == 0xFEFF) {
          // The second half of a pair, and the BOM, are not counted.
          continue
        } else {
          before += 1
        }
      }
      raise bad_utf8(line, before)
    }
  }
  let lines : Array[Array[Int32]] = []
  let mut cur : Array[Int32] = []
  for i = 0; i < all.length(); i = i + 1 {
    let c = all[i]
    if i == 0 && c == 0xFEFF {
      continue
    }
    if c == 0x0A {
      lines.push(cur)
      cur = []
    } else {
      cur.push(c)
    }
  }
  lines.push(cur)
  lines
}

///|
fn text_of(s : Array[Int32], start : Int32, end : Int32) -> String {
  let out = StringBuilder()
  for i = start; i < end; i = i + 1 {
    out.write_char(s[i].unsafe_to_char())
  }
  out.to_string()
}
