window.deadspinResultShare = (() => {
  const COPY_PROMPT = "Select Copy to keep the challenge link.";
  const META_KEY = "deadspin_meta_v1";
  let activeRun = 0;
  let closePanel;

  function selectLink(link, onClose) {
    closePanel?.(false);
    const dialog = document.createElement("dialog");
    dialog.setAttribute("aria-label", "Copy challenge link");
    dialog.style.cssText = "box-sizing:border-box;width:min(92vw,32rem);padding:1.25rem;" +
      "border:2px solid #ffe082;border-radius:12px;color:#fff;background:#23212f;font:16px system-ui";
    const label = document.createElement("label");
    label.textContent = "Copy this challenge link";
    const field = document.createElement("input");
    field.type = "text";
    field.readOnly = true;
    field.value = link;
    field.style.cssText = "box-sizing:border-box;width:100%;margin:0.75rem 0;padding:0.75rem;font:inherit";
    label.append(field);
    const close = document.createElement("button");
    close.textContent = "Close";
    close.style.cssText = "min-height:44px;padding:0 1rem;font:inherit";
    let closed = false;
    let suppressNotify = false;
    const cleanUp = () => {
      if (closed) return;
      closed = true;
      dialog.remove();
      if (closePanel === dismiss) {
        closePanel = undefined;
        document.querySelector("canvas")?.focus();
      }
      if (!suppressNotify) onClose?.();
    };
    const dismiss = (notify = true) => {
      if (closed) return;
      if (!notify) suppressNotify = true;
      if (typeof dialog.close === "function") dialog.close();
      cleanUp();
    };
    closePanel = dismiss;
    close.addEventListener("click", () => dismiss(true));
    dialog.addEventListener("close", cleanUp);
    dialog.append(label, close);
    document.body.append(dialog);
    if (typeof dialog.showModal === "function") {
      dialog.showModal();
    } else {
      dialog.open = true;
      dialog.style.cssText += ";position:fixed;inset:0;height:max-content;margin:auto;z-index:1000";
    }
    field.focus();
    field.select();
    field.setSelectionRange(0, link.length);
  }

  return {
    reset(run) {
      activeRun = run;
      closePanel?.(false);
    },

    dismiss() {
      closePanel?.(false);
    },

    share(encoded, filename, finish, run) {
      closePanel?.(false);
      const fallback = () => finish(run, "Sharing unavailable. Use Save PNG.");
      try {
        const bytes = Uint8Array.from(atob(encoded), char => char.charCodeAt(0));
        const file = new File([bytes], filename, { type: "image/png" });
        const data = { files: [file] };
        if (navigator.share && (!navigator.canShare || navigator.canShare(data))) {
          navigator.share(data).then(
            () => finish(run, "Card shared."),
            error => error.name === "AbortError"
              ? finish(run, "Share canceled. Use Save PNG.")
              : fallback()
          );
          return;
        }
      } catch {
        // Sharing can fail synchronously inside a restricted browser.
      }
      fallback();
    },

    readMeta() {
      try {
        return window.localStorage?.getItem(META_KEY) ?? "";
      } catch {
        return "";
      }
    },

    writeMeta(raw) {
      try {
        if (!window.localStorage) return false;
        window.localStorage.setItem(META_KEY, String(raw));
        return true;
      } catch {
        return false;
      }
    },

    copy(seed, coreOrFinish, maybeFinish, maybeRun) {
      closePanel?.(false);
      const hasCore = typeof coreOrFinish === "string";
      const core = hasCore ? coreOrFinish : "brass";
      const finish = hasCore ? maybeFinish : coreOrFinish;
      const run = hasCore ? maybeRun : maybeFinish;
      const url = new URL(window.location.href);
      for (const key of [...url.searchParams.keys()]) {
        if (key.startsWith("qa_")) url.searchParams.delete(key);
      }
      if (core && core !== "brass") {
        url.searchParams.set("core", core);
      } else {
        url.searchParams.delete("core");
      }
      url.searchParams.set("seed", seed);
      const link = url.href;
      const fallback = () => {
        if (run !== activeRun) return;
        selectLink(link, () => {
          if (run === activeRun) finish(run, "");
        });
        finish(run, COPY_PROMPT);
      };
      try {
        if (navigator.clipboard?.writeText) {
          navigator.clipboard.writeText(link).then(
            () => finish(run, "Link copied!"),
            fallback
          );
          return;
        }
      } catch {
        // Clipboard writes can also fail synchronously.
      }
      fallback();
    }
  };
})();
