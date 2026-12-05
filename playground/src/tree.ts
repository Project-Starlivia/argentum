// Writes the tree that `parse` gives, as it is written in JavaScript, with a
// class on each part, to colour it.
//
// An object has the keys it has: `name`, `value`, `exact`, `children`.
//
// What fits on one line is written on one line.
import type { AgObject, AgValue } from "@starlivia/argentum";

/** The longest line, in characters, that is not broken. */
const width = 72;

type Part =
  | { text: string; className: string }
  | { open: string; close: string; entries: { key: string | null; part: Part }[] };

const atom = (className: string, text: string): Part => ({ className, text });

const stringPart = (text: string) => atom("tree-string", JSON.stringify(text));

function objectsPart(objects: AgObject[]): Part {
  return {
    open: "[",
    close: "]",
    entries: objects.map((object) => ({ key: null, part: objectPart(object) })),
  };
}

function objectPart(object: AgObject): Part {
  const entries: { key: string; part: Part }[] = [];
  if (object.name !== undefined) entries.push({ key: "name", part: stringPart(object.name) });
  entries.push({ key: "value", part: valuePart(object.value) });
  if (object.exact !== undefined) entries.push({ key: "exact", part: stringPart(object.exact) });
  if (object.children) entries.push({ key: "children", part: objectsPart(object.children) });
  return { open: "{", close: "}", entries };
}

function valuePart(value: AgValue): Part {
  if (Array.isArray(value)) return objectsPart(value);
  switch (typeof value) {
    case "string":
      return stringPart(value);
    case "boolean":
      return atom("tree-boolean", String(value));
    case "number":
      // `String` writes -0 as `0`.
      return atom("tree-number", Object.is(value, -0) ? "-0" : String(value));
    default:
      return atom("tree-null", "null");
  }
}

/** How long `part` is on one line. */
function length(part: Part): number {
  if ("text" in part) return part.text.length;
  if (part.entries.length === 0) return 2;
  // `{ ` and ` }` around what is in an object, `, ` between.
  const around = part.open === "{" ? 4 : 2;
  return part.entries.reduce(
    (sum, { key, part }) => sum + (key === null ? 0 : key.length + 2) + length(part),
    around + (part.entries.length - 1) * 2,
  );
}

function span(className: string, text: string): HTMLElement {
  const element = document.createElement("span");
  element.className = className;
  element.textContent = text;
  return element;
}

const punctuation = (text: string) => span("tree-punctuation", text);

/**
 * `indent` is the indent of the line `part` begins on, and `start` is how far
 * into that line it begins.
 */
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
  const pad = line && open === "{" ? " " : "";
  out.append(punctuation(open), line ? pad : "\n");
  entries.forEach(({ key, part }, index) => {
    if (!line) out.append(inner);
    let at = inner.length;
    if (key !== null) {
      out.append(span("tree-key", key), punctuation(":"), " ");
      at += key.length + 2;
    }
    write(out, part, inner, at);
    if (index < entries.length - 1) out.append(punctuation(","), line ? " " : "");
    if (!line) out.append("\n");
  });
  out.append(line ? pad : indent, punctuation(close));
}

/** Puts `objects` in `out`. */
export function showTree(out: HTMLElement, objects: AgObject[]) {
  out.replaceChildren();
  write(out, objectsPart(objects), "", 0);
}
