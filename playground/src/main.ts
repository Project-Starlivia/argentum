import "./style.css";
import { type AgDiagnostic, parse, renderError } from "@starlivia/argentum";
import { createEditor } from "./editor";
import { showTree } from "./tree";
import { sample } from "./sample";

const $ = (id: string) => document.getElementById(id)!;

function showError(error: AgDiagnostic | null, source: string) {
  const box = $("error");
  box.replaceChildren();
  box.className = error ? "error" : "ok";
  if (!error) {
    box.textContent = "No error.";
    return;
  }
  const place = document.createElement("button");
  place.textContent = `line ${error.span.start.line}, column ${error.span.start.column}`;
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
  rendered.textContent = renderError(error, source);
  box.append(rendered);
}

function update(source: string) {
  const tree = $("tree");
  const read = parse(source);
  if (!read.ok) {
    editor.mark(read.error);
    showError(read.error, source);
    // What was shown before stays, greyed: the document is not read.
    tree.classList.add("stale");
    return;
  }
  editor.mark(null);
  showError(null, source);
  tree.classList.remove("stale");
  showTree(tree, read.value);
}

const editor = createEditor($("editor"), sample, update);
update(sample);
