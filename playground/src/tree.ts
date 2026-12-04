// Shows the tree, in the words of SPEC.md.
import type { ListObject, Nested, Pair, Value } from "./argentum";

function el(tag: string, className: string, text?: string): HTMLElement {
  const element = document.createElement(tag);
  if (className) element.className = className;
  if (text !== undefined) element.textContent = text;
  return element;
}

const kind = (text: string) => el("span", "kind", text);

/** A raw value on its line: its type, then the value. */
function raw(value: Value): HTMLElement[] {
  switch (value.kind) {
    case "string":
      // As JSON writes a string, so that whitespace and line breaks show.
      return [kind("string"), el("code", "string", JSON.stringify(value.value))];
    case "number":
    case "boolean":
      return [kind(value.kind), el("code", value.kind, String(value.value))];
    case "null":
      return [kind("null")];
    default:
      return [];
  }
}

function list(items: HTMLElement[]): HTMLElement {
  const ul = el("ul", "");
  for (const item of items) ul.append(item);
  return ul;
}

/** A row, and under it what the value is made of when it is not raw. */
function row(head: HTMLElement[], value: Value | Nested): HTMLElement {
  const li = el("li", "");
  const line = el("div", "row");
  line.append(...head);
  li.append(line);
  switch (value.kind) {
    case "inline list":
      line.append(kind(value.kind));
      li.append(list(value.of.map((item) => row([], item))));
      break;
    case "inline objects":
      line.append(kind(value.kind));
      li.append(list(value.of.map(pair)));
      break;
    case "nested list":
    case "nested objects":
      line.append(kind(value.kind));
      li.append(list(value.of.map(listObject)));
      break;
    default:
      line.append(...raw(value));
  }
  return li;
}

function pair(pair: Pair): HTMLElement {
  return row([kind("pair"), el("span", "name", pair.name)], pair.value);
}

function listObject(object: ListObject): HTMLElement {
  const head =
    object.kind === "value object"
      ? [kind("list object"), kind("value object")]
      : [
          ...(object.list ? [kind("list object")] : []),
          kind("object"),
          el("span", "name", object.name),
        ];
  const li = row(head, object.value);
  if (object.children) {
    const children = el("div", "children");
    children.append(el("span", "label", "children"), kind(object.children.kind));
    li.append(children, list(object.children.of.map(listObject)));
  }
  return li;
}

export function renderTree(document: ListObject[]): HTMLElement {
  if (document.length === 0) {
    return el("p", "empty", "A document with zero objects.");
  }
  return list(document.map(listObject));
}
