import assert from "node:assert/strict";
import fs from "node:fs";
import vm from "node:vm";

const scriptUrl = new URL("../scripts/result_share.js", import.meta.url);
const scriptSource = fs.readFileSync(scriptUrl, "utf8");

function makeDom({ href = "https://example.test/play/?ref=t25&qa_bowl=2&qa_phase=boss&qa_god=1#arena", clipboard, localStorage, asyncCloseEvent = true } = {}) {
  const dialogs = [];
  let canvasFocused = 0;
  const pendingTimers = [];
  const canvas = {
    focus() {
      canvasFocused += 1;
    }
  };

  function makeElement(tag) {
    const listeners = new Map();
    const children = [];
    const attrs = new Map();
    const el = {
      tagName: tag.toUpperCase(),
      style: { cssText: "" },
      textContent: "",
      type: "",
      readOnly: false,
      value: "",
      open: false,
      focused: false,
      selected: false,
      selectionRange: null,
      children,
      setAttribute(k, v) {
        attrs.set(k, v);
      },
      getAttribute(k) {
        return attrs.get(k);
      },
      append(...nodes) {
        children.push(...nodes);
      },
      addEventListener(type, fn) {
        if (!listeners.has(type)) listeners.set(type, []);
        listeners.get(type).push(fn);
      },
      dispatch(type, event = {}) {
        for (const fn of listeners.get(type) ?? []) fn(event);
      },
      focus() {
        el.focused = true;
      },
      select() {
        el.selected = true;
      },
      setSelectionRange(start, end) {
        el.selectionRange = [start, end];
      },
      remove() {
        const idx = dialogs.indexOf(el);
        if (idx >= 0) dialogs.splice(idx, 1);
      }
    };
    if (tag === "dialog") {
      el.showModal = () => {
        el.open = true;
      };
      el.close = () => {
        if (!el.open) return;
        el.open = false;
        if (asyncCloseEvent) {
          pendingTimers.push(() => el.dispatch("close"));
        } else {
          el.dispatch("close");
        }
      };
    }
    return el;
  }

  const document = {
    createElement: makeElement,
    body: {
      append(node) {
        dialogs.push(node);
      }
    },
    querySelector(sel) {
      return sel === "canvas" ? canvas : null;
    }
  };

  const navigator = { clipboard };
  const window = { location: { href }, localStorage };
  const context = vm.createContext({
    window,
    document,
    navigator,
    URL,
    File: globalThis.File,
    Uint8Array,
    atob
  });
  vm.runInContext(scriptSource, context);

  return {
    api: window.deadspinResultShare,
    dialogs,
    navigator,
    flushCloseEvents() {
      while (pendingTimers.length > 0) pendingTimers.shift()();
    },
    get canvasFocused() {
      return canvasFocused;
    }
  };
}

// 1. Granted clipboard copies sanitized link and opens no fallback panel.
{
  let copied = null;
  const events = [];
  const env = makeDom({
    clipboard: {
      writeText(text) {
        copied = text;
        return Promise.resolve();
      }
    }
  });
  env.api.reset(1);
  env.api.copy("46", (run, msg) => events.push([run, msg]), 1);
  await Promise.resolve();
  assert.equal(copied, "https://example.test/play/?ref=t25&seed=46#arena");
  assert.deepEqual(events, [[1, "Link copied!"]]);
  assert.equal(env.dialogs.length, 0);
}

// 2. Denied clipboard opens panel, and clicking Close clears the copy prompt once (even after queued close event).
{
  const events = [];
  const env = makeDom({
    clipboard: {
      writeText() {
        return Promise.reject(new Error("NotAllowedError"));
      }
    },
    asyncCloseEvent: true
  });
  env.api.reset(2);
  env.api.copy("77", (run, msg) => events.push([run, msg]), 2);
  await new Promise(r => setTimeout(r, 0));

  assert.equal(env.dialogs.length, 1);
  assert.deepEqual(events, [[2, "Select Copy to keep the challenge link."]]);
  const dialog = env.dialogs[0];
  const input = dialog.children[0].children[0];
  const closeButton = dialog.children[1];
  assert.equal(input.value, "https://example.test/play/?ref=t25&seed=77#arena");
  assert.equal(input.selected, true);

  closeButton.dispatch("click", { type: "click" });
  assert.equal(env.dialogs.length, 0);
  assert.equal(env.canvasFocused, 1);
  assert.deepEqual(events, [
    [2, "Select Copy to keep the challenge link."],
    [2, ""]
  ]);

  // Queued native close event must not emit a duplicate clear callback.
  env.flushCloseEvents();
  assert.deepEqual(events, [
    [2, "Select Copy to keep the challenge link."],
    [2, ""]
  ]);
}

// 3. Native dialog close (e.g. Escape key) also clears the copy prompt once.
{
  const events = [];
  const env = makeDom({ clipboard: undefined });
  env.api.reset(3);
  env.api.copy("99", (run, msg) => events.push([run, msg]), 3);
  assert.equal(env.dialogs.length, 1);
  assert.deepEqual(events, [[3, "Select Copy to keep the challenge link."]]);

  const dialog = env.dialogs[0];
  dialog.open = false;
  dialog.dispatch("close");
  assert.equal(env.dialogs.length, 0);
  assert.equal(env.canvasFocused, 1);
  assert.deepEqual(events, [
    [3, "Select Copy to keep the challenge link."],
    [3, ""]
  ]);
}

// 4. Programmatic dismissals (re-copy, dismiss, reset) do not emit stale empty callbacks.
{
  const events = [];
  const env = makeDom({ clipboard: undefined, asyncCloseEvent: false });
  env.api.reset(4);
  env.api.copy("10", (run, msg) => events.push([run, msg]), 4);
  env.api.copy("10", (run, msg) => events.push([run, msg]), 4);
  assert.equal(env.dialogs.length, 1);
  assert.deepEqual(events, [
    [4, "Select Copy to keep the challenge link."],
    [4, "Select Copy to keep the challenge link."]
  ]);

  env.api.dismiss();
  assert.equal(env.dialogs.length, 0);
  assert.equal(events.length, 2);

  env.api.copy("10", (run, msg) => events.push([run, msg]), 4);
  assert.equal(env.dialogs.length, 1);
  env.api.reset(5);
  assert.equal(env.dialogs.length, 0);
  assert.equal(events.length, 3);
}

// 5. Fallback when showModal/close are absent and when share() supersedes an open panel.
{
  const events = [];
  const env = makeDom({ clipboard: undefined });
  const origCreate = env.dialogs;
  env.api.reset(6);
  env.api.copy("12", (run, msg) => events.push([run, msg]), 6);
  assert.equal(origCreate.length, 1);
  delete origCreate[0].close;
  origCreate[0].children[1].dispatch("click", { type: "click" });
  assert.equal(origCreate.length, 0);
  assert.deepEqual(events, [
    [6, "Select Copy to keep the challenge link."],
    [6, ""]
  ]);

  env.api.copy("12", (run, msg) => events.push([run, msg]), 6);
  assert.equal(origCreate.length, 1);
  env.api.share(btoa("png"), "deadspin-12.png", (run, msg) => events.push([run, msg]), 6);
  assert.equal(origCreate.length, 0);
  assert.deepEqual(events, [
    [6, "Select Copy to keep the challenge link."],
    [6, ""],
    [6, "Select Copy to keep the challenge link."],
    [6, "Sharing unavailable. Use Save PNG."]
  ]);
}

// 6. Non-Brass core sets core=<slug>, Brass deletes stale core, and all qa_* params are stripped.
{
  let copied = null;
  const events = [];
  const env = makeDom({
    href: "https://example.test/play/?ref=m5&core=surge&qa_fps=1&qa_unlock=1&qa_hints=1&qa_core=glass&qa_tutorial=1#arena",
    clipboard: {
      writeText(text) {
        copied = text;
        return Promise.resolve();
      }
    }
  });
  env.api.reset(7);
  env.api.copy("20261201", "glass", (run, msg) => events.push([run, msg]), 7);
  await Promise.resolve();
  assert.equal(copied, "https://example.test/play/?ref=m5&core=glass&seed=20261201#arena");
  env.api.copy("20261201", "brass", (run, msg) => events.push([run, msg]), 7);
  await Promise.resolve();
  assert.equal(copied, "https://example.test/play/?ref=m5&seed=20261201#arena");
  assert.deepEqual(events, [
    [7, "Link copied!"],
    [7, "Link copied!"]
  ]);
}

// 7. localStorage meta read/write works and handles blocked storage safely without throwing.
{
  const store = new Map();
  const okEnv = makeDom({
    localStorage: {
      getItem(k) {
        return store.get(k) ?? null;
      },
      setItem(k, v) {
        store.set(k, v);
      }
    }
  });
  assert.equal(okEnv.api.readMeta(), "");
  assert.equal(okEnv.api.writeMeta('{"version":1,"unlocked":[0,1],"selected":1,"hints_done":true}'), true);
  assert.equal(okEnv.api.readMeta(), '{"version":1,"unlocked":[0,1],"selected":1,"hints_done":true}');

  const blockedEnv = makeDom({
    localStorage: {
      getItem() {
        throw new Error("SecurityError");
      },
      setItem() {
        throw new Error("QuotaExceededError");
      }
    }
  });
  assert.equal(blockedEnv.api.readMeta(), "");
  assert.equal(blockedEnv.api.writeMeta("{}"), false);
}

console.log("result_share_test: ok");
