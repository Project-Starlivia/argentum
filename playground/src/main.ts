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

/** Loads an example. What is shown is for the text of the file. */
function load(source: string) {
  const kept = editor.setSource(source);
  update(source);
  $("changed").hidden = kept;
}

// The tabs.
const tabs = ["tree", "written"];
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
  $("changed").hidden = true;
  const result = read(source);
  const tree = $("tree");
  const written = $("written");
  if ("error" in result) {
    editor.mark(result.error);
    showError(result.error);
    // What was shown before stays, greyed: the document is not read.
    tree.classList.add("stale");
    written.classList.add("stale");
    return;
  }
  editor.mark(null);
  showError(null);
  tree.classList.remove("stale");
  written.classList.remove("stale");
  tree.replaceChildren(renderTree(result.document));
  const text = document.createElement("pre");
  if ("written" in result) {
    text.textContent = result.written;
  } else {
    text.className = "error";
    text.textContent = result.writeError;
  }
  const note = document.createElement("p");
  note.className = "note";
  note.textContent = "What stringify writes for the tree.";
  written.replaceChildren(note, text);
}

const editor = createEditor($("editor"), "", update);
load(examples[0].source);
