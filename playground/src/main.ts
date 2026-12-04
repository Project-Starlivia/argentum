import "./style.css";
import { read, type Diagnostic } from "./argentum";
import { createEditor } from "./editor";
import { examples } from "./examples";
import { renderTree } from "./tree";

const $ = (id: string) => document.getElementById(id)!;

// The examples.
const select = $("examples") as HTMLSelectElement;
const groups = new Map<string, HTMLOptGroupElement>();
examples.forEach((example, index) => {
  let group = groups.get(example.group);
  if (!group) {
    group = document.createElement("optgroup");
    group.label = example.group;
    groups.set(example.group, group);
    select.append(group);
  }
  group.append(new Option(example.name, String(index)));
});
select.addEventListener("change", () => load(examples[Number(select.value)].source));

function load(source: string) {
  editor.setSource(source);
  update(source);
}

// The tabs.
const tabs = ["tree", "json", "written"];
for (const name of tabs) {
  $(`tab-${name}`).addEventListener("click", () => {
    for (const other of tabs) {
      $(`tab-${other}`).setAttribute("aria-selected", String(other === name));
      $(other).hidden = other !== name;
    }
  });
}

function showError(error: Diagnostic | null) {
  const box = $("error");
  box.replaceChildren();
  box.className = error ? "error" : "ok";
  if (!error) {
    box.textContent = "No error.";
    return;
  }
  const place = document.createElement("button");
  place.textContent = `line ${error.start.line}, column ${error.start.column}`;
  place.addEventListener("click", () => editor.reveal(error));
  const code = document.createElement("code");
  code.className = "code";
  code.textContent = error.code;
  const head = document.createElement("div");
  head.append(code, " ", error.message, " ", place);
  box.append(head);
  if (error.help) {
    const help = document.createElement("div");
    help.className = "help";
    help.textContent = `help: ${error.help}`;
    box.append(help);
  }
  const rendered = document.createElement("pre");
  rendered.textContent = error.rendered;
  box.append(rendered);
}

function update(source: string) {
  const result = read(source);
  const panels = tabs.map($);
  const [tree, json, written] = panels;
  if ("error" in result) {
    editor.mark(result.error);
    showError(result.error);
    // What was shown before stays, greyed: the document is not read.
    for (const panel of panels) panel.classList.add("stale");
    return;
  }
  editor.mark(null);
  showError(null);
  for (const panel of panels) panel.classList.remove("stale");
  tree.replaceChildren(renderTree(result.document));
  const data = document.createElement("pre");
  data.textContent = JSON.stringify(result.document, null, 2);
  json.replaceChildren(
    note("The tree, as JSON. It is not Argentum turned into JSON: every thing has its kind next to it."),
    data,
  );
  const text = document.createElement("pre");
  if ("written" in result) {
    text.textContent = result.written;
  } else {
    text.className = "error";
    text.textContent = result.writeError;
  }
  written.replaceChildren(note("What stringify writes for the tree."), text);
}

function note(text: string): HTMLElement {
  const p = document.createElement("p");
  p.className = "note";
  p.textContent = text;
  return p;
}

const editor = createEditor($("editor"), update);
load(examples[0].source);
