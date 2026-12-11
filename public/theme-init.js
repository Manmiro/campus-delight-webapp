try {
  var theme = localStorage.getItem("cd-theme");
  if (
    theme === "dark" ||
    (!theme && window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches)
  ) {
    document.documentElement.classList.add("dark");
  }
} catch (_) {
  // Theme preference is optional; rendering must continue if storage is blocked.
}
