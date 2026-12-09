"use strict";

const https = require("https");

function sendBody(method, url, body, headers) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    const bodyBuf = Buffer.from(body);
    const req = https.request(
      {
        hostname: u.hostname,
        path: u.pathname + u.search,
        method,
        headers: { ...headers, "Content-Length": bodyBuf.length },
      },
      (res) => {
        let data = "";
        res.on("data", (c) => (data += c));
        res.on("end", () => resolve(data));
      },
    );
    req.on("error", reject);
    req.write(bodyBuf);
    req.end();
  });
}

function httpPost(url, body, headers) {
  return sendBody("POST", url, body, headers);
}

function httpPut(url, body, headers) {
  return sendBody("PUT", url, body, headers);
}

function httpGet(url, headers) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    https
      .get(
        { hostname: u.hostname, path: u.pathname + u.search, headers },
        (res) => {
          let data = "";
          res.on("data", (c) => (data += c));
          res.on("end", () => resolve(data));
        },
      )
      .on("error", reject);
  });
}

module.exports = { httpGet, httpPost, httpPut };
