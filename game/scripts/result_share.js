(() => ({
  share(encoded, filename, finish, run) {
    try {
      const bytes = Uint8Array.from(atob(encoded), char => char.charCodeAt(0));
      const file = new File([bytes], filename, { type: "image/png" });
      const data = { files: [file] };
      if (navigator.canShare?.(data) && navigator.share) {
        navigator.share(data).then(
          () => finish(run, "Card shared."),
          error => finish(run, error.name === "AbortError" ? "" : "Share unavailable. Use Save PNG.")
        );
        return;
      }
    } catch {
      // Some browsers expose Web Share but cannot share PNG files.
    }
    finish(run, "Share unavailable. Use Save PNG.");
  },

  copy(seed, finish, run) {
    const url = new URL(window.location.href);
    url.searchParams.set("seed", seed);
    const link = url.href;
    const showLink = () => {
      window.prompt("Copy this challenge link:", link);
      finish(run, "");
    };
    try {
      if (navigator.clipboard?.writeText) {
        navigator.clipboard.writeText(link).then(
          () => finish(run, "Challenge link copied."),
          showLink
        );
        return;
      }
    } catch {
      // The selectable link also works in browsers without clipboard permission.
    }
    showLink();
  }
}))()
