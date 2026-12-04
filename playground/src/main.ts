import "./style.css";
import { read, type Diagnostic } from "./argentum";
import { createEditor } from "./editor";
import { showTree } from "./json";
import { sample } from "./sample";

const $ = (id: string) => document.getElementById(id)!;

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
  const json = $("json");
  if ("error" in result) {
    editor.mark(result.error);
    showError(result.error);
    // What was shown before stays, greyed: the document is not read.
    json.classList.add("stale");
    return;
  }
  editor.mark(null);
  showError(null);
  json.classList.remove("stale");
  showTree(json, result.document);
}

const editor = createEditor($("editor"), sample, update);
update(sample);
