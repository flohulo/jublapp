"use strict";

const https = require("https");

// Ohne Zeitlimit würde ein hängender Google-Aufruf die Function bis zum
// Netlify-Limit blockieren (z. B. beim Speichern von Strikes oder Rapporten).
const TIMEOUT_MS = 20000;

function httpRequest(url, options, body) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    const req = https.request(
      {
        hostname: u.hostname,
        path: u.pathname + u.search,
        timeout: TIMEOUT_MS,
        ...options,
      },
      (res) => {
        let data = "";
        res.on("data", (c) => (data += c));
        res.on("end", () => resolve(data));
      },
    );
    req.on("timeout", () => req.destroy(new Error("Zeitüberschreitung bei " + u.hostname)));
    req.on("error", reject);
    if (body) req.write(body);
    req.end();
  });
}

function sendBody(method, url, body, headers) {
  const bodyBuf = Buffer.from(body);
  return httpRequest(
    url,
    { method, headers: { ...headers, "Content-Length": bodyBuf.length } },
    bodyBuf,
  );
}

function httpPost(url, body, headers) {
  return sendBody("POST", url, body, headers);
}

function httpPut(url, body, headers) {
  return sendBody("PUT", url, body, headers);
}

function httpGet(url, headers) {
  return httpRequest(url, { method: "GET", headers });
}

module.exports = { httpGet, httpPost, httpPut };
