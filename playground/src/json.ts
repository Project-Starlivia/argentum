// Writes the tree as JSON, with a class on each part, to colour it.
//
// An object is `{"name": …, "value": …, "children": …}`, with null for a
// name or for children that are not there. A raw value is the JSON value of
// the same type, and a value that is objects is an array of them.
//
// What fits on one line is written on one line.
import type { AgObject, Value } from "./argentum";

/** The longest line, in characters, that is not broken. */
const width = 72;

type Part =
  | { text: string; className: string }
  | { open: string; close: string; entries: { key: string | null; part: Part }[] };

const atom = (className: string, text: string): Part => ({ className, text });

function objectsPart(objects: AgObject[]): Part {
  return {
    open: "[",
    close: "]",
    entries: objects.map((object) => ({ key: null, part: objectPart(object) })),
  };
}

function objectPart(object: AgObject): Part {
  return {
    open: "{",
    close: "}",
    entries: [
      {
        key: "name",
        part:
          object.name === null
            ? atom("json-null", "null")
            : atom("json-string", JSON.stringify(object.name)),
      },
      { key: "value", part: valuePart(object.value) },
      {
        key: "children",
        part: object.children ? objectsPart(object.children) : atom("json-null", "null"),
      },
    ],
  };
}

function valuePart(value: Value): Part {
  switch (value.kind) {
    case "string":
      return atom("json-string", JSON.stringify(value.value));
    case "boolean":
      return atom("json-boolean", String(value.value));
    // The text of a number is a JSON number.
    case "number":
      return atom("json-number", value.value);
    case "null":
      return atom("json-null", "null");
    case "objects":
      return objectsPart(value.of);
  }
}

/** How long `part` is on one line. */
function length(part: Part): number {
  if ("text" in part) return part.text.length;
  if (part.entries.length === 0) return 2;
  // `{ ` and ` }` around what is in an object, `, ` between.
  const around = part.open === "{" ? 4 : 2;
  return part.entries.reduce(
    (sum, { key, part }) => sum + (key === null ? 0 : key.length + 4) + length(part),
    around + (part.entries.length - 1) * 2,
  );
}

function span(className: string, text: string): HTMLElement {
  const element = document.createElement("span");
  element.className = className;
  element.textContent = text;
  return element;
}

const punctuation = (text: string) => span("json-punctuation", text);

/** `start` is how far into its line `part` begins. */
function write(out: HTMLElement, part: Part, indent: string, start: number) {
  if ("text" in part) {
    out.append(span(part.className, part.text));
    return;
  }
  const { open, close, entries } = part;
  if (entries.length === 0) {
    out.append(punctuation(open + close));
    return;
  }
  // One more for the `,` that may follow.
  const line = start + length(part) + 1 <= width;
  const inner = indent + "  ";
  const pad = open === "{" ? " " : "";
  out.append(punctuation(open), line ? pad : "\n");
  entries.forEach(({ key, part }, index) => {
    if (!line) out.append(inner);
    let at = inner.length;
    if (key !== null) {
      out.append(span("json-key", JSON.stringify(key)), punctuation(":"), " ");
      at += key.length + 4;
    }
    write(out, part, inner, at);
    if (index < entries.length - 1) out.append(punctuation(","), line ? " " : "");
    if (!line) out.append("\n");
  });
  out.append(line ? pad : indent, punctuation(close));
}

/** Puts `objects` in `out` as JSON. */
export function showTree(out: HTMLElement, objects: AgObject[]) {
  out.replaceChildren();
  write(out, objectsPart(objects), "", 0);
}
