// Writes a value as JSON, as `JSON.stringify(value, null, 2)` does, with a
// class on each part, to colour it.

function span(className: string, text: string): HTMLElement {
  const element = document.createElement("span");
  element.className = className;
  element.textContent = text;
  return element;
}

function write(out: HTMLElement, value: unknown, indent: string) {
  if (value === null || typeof value !== "object") {
    const kind = value === null ? "null" : typeof value;
    out.append(span(`json-${kind}`, JSON.stringify(value)));
    return;
  }
  const array = Array.isArray(value);
  const entries = array
    ? value.map((item) => [null, item] as const)
    : Object.entries(value).map(([key, item]) => [key, item] as const);
  const [open, close] = array ? "[]" : "{}";
  if (entries.length === 0) {
    out.append(span("json-punctuation", open + close));
    return;
  }
  const inner = indent + "  ";
  out.append(span("json-punctuation", open), "\n");
  entries.forEach(([key, item], index) => {
    out.append(inner);
    if (key !== null) {
      out.append(
        span("json-key", JSON.stringify(key)),
        span("json-punctuation", ":"),
        " ",
      );
    }
    write(out, item, inner);
    if (index < entries.length - 1) out.append(span("json-punctuation", ","));
    out.append("\n");
  });
  out.append(indent, span("json-punctuation", close));
}

/** Puts `value` in `out` as JSON. */
export function showJson(out: HTMLElement, value: unknown) {
  out.replaceChildren();
  write(out, value, "");
}
