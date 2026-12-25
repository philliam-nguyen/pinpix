// Shared fetch wrapper for state-changing requests.
// The csrf_token cookie is httponly, so JS can't read it; instead we ask the
// backend for a token and send it in the X-CSRFToken header, which
// Flask-WTF's CSRFProtect checks on every POST/PUT/PATCH/DELETE.
export const csrfFetch = async (url, options = {}) => {
  options.method = options.method || "GET";
  options.headers = options.headers || {};

  if (options.method.toUpperCase() !== "GET") {
    // Only set a JSON Content-Type for string bodies. FormData bodies are
    // left alone so the browser sets the multipart boundary itself.
    if (typeof options.body === "string" && !options.headers["Content-Type"]) {
      options.headers["Content-Type"] = "application/json";
    }

    const tokenResponse = await fetch("/api/auth/csrf-token");
    if (!tokenResponse.ok) {
      throw new Error("failed to fetch CSRF token");
    }
    const data = await tokenResponse.json();
    options.headers["X-CSRFToken"] = data.csrf_token;
  }

  return fetch(url, options);
};
