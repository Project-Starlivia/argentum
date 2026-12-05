// Writes the tree as JSON, with a class on each part, to colour it.
//
// An object is `{"name": …, "value": …, "children": …}`, with null for a
// name or for children that are not there. A raw value is the JSON value of
// the same type, and a value that is objects is an array of them.
//
// What fits on one line is written on one line. What does not can be closed
// and opened, as in the console of a browser.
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

/**
 * The brackets that are closed, each by where it is in the tree: the keys
 * and the indexes from the top. They stay closed when the tree is written
 * again.
 */
const closed = new Set<string>();

/** What stands for what is in closed brackets. */
function summary({ open, entries }: Extract<Part, { open: string }>): HTMLElement {
  const out = span("json-summary", "");
  if (open === "[") {
    out.append(`… ${entries.length} ${entries.length === 1 ? "object" : "objects"}`);
    return out;
  }
  // The name says which object it is.
  const [{ key, part }] = entries;
  out.append(" ", span("json-key", JSON.stringify(key)), punctuation(":"), " ");
  if ("text" in part) out.append(span(part.className, part.text));
  out.append(punctuation(","), " … ");
  return out;
}

/**
 * `indent` is the indent of the line `part` begins on, `start` is how far
 * into that line it begins, and `path` is where it is in the tree.
 */
function write(out: HTMLElement, part: Part, indent: string, start: number, path: string) {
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
  // What is over lines can be closed. It is in an element of its own, that
  // closes by a class.
  let body = out;
  if (!line) {
    const node = span("json-node", "");
    const toggle = document.createElement("button");
    toggle.className = "json-toggle";
    // At the start of the line, in the two columns before its text.
    toggle.style.left = `${indent.length}ch`;
    const set = (isClosed: boolean) => {
      node.classList.toggle("closed", isClosed);
      toggle.setAttribute("aria-expanded", String(!isClosed));
      toggle.setAttribute("aria-label", isClosed ? "Open" : "Close");
    };
    const flip = () => {
      const isClosed = !closed.has(path);
      if (isClosed) closed.add(path);
      else closed.delete(path);
      set(isClosed);
    };
    toggle.addEventListener("click", flip);
    const short = summary(part);
    short.addEventListener("click", flip);
    body = span("json-body", "");
    node.append(toggle, punctuation(open), body, short, punctuation(close));
    set(closed.has(path));
    out.append(node);
  } else {
    out.append(punctuation(open), pad);
  }
  if (!line) body.append("\n");
  entries.forEach(({ key, part }, index) => {
    if (!line) body.append(inner);
    let at = inner.length;
    if (key !== null) {
      body.append(span("json-key", JSON.stringify(key)), punctuation(":"), " ");
      at += key.length + 4;
    }
    write(body, part, inner, at, `${path}/${key ?? index}`);
    if (index < entries.length - 1) body.append(punctuation(","), line ? " " : "");
    if (!line) body.append("\n");
  });
  if (line) out.append(pad, punctuation(close));
  else body.append(indent);
}

/** Puts `objects` in `out` as JSON. What is over lines can be closed. */
export function showTree(out: HTMLElement, objects: AgObject[]) {
  out.replaceChildren();
  write(out, objectsPart(objects), "", 0, "");
}
