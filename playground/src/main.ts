import "./style.css";
import { AgParseError, parse } from "@starlivia/argentum";
import { createEditor } from "./editor";
import { showTree } from "./tree";
import { sample } from "./sample";

const $ = (id: string) => document.getElementById(id)!;

function showError(error: AgParseError | null) {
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
  rendered.textContent = error.render();
  box.append(rendered);
}

function update(source: string) {
  const tree = $("tree");
  let objects;
  try {
    objects = parse(source);
  } catch (error) {
    if (!(error instanceof AgParseError)) throw error;
    editor.mark(error);
    showError(error);
    // What was shown before stays, greyed: the document is not read.
    tree.classList.add("stale");
    return;
  }
  editor.mark(null);
  showError(null);
  tree.classList.remove("stale");
  showTree(tree, objects);
}

const editor = createEditor($("editor"), sample, update);
update(sample);
