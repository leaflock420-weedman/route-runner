import { chromium } from "playwright";

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage();
const errors = [];
page.on("pageerror", (e) => errors.push(`page:${e.message}`));
page.on("console", (m) => {
  if (m.type() === "error") errors.push(`console:${m.text()}`);
});

const url = process.argv[2] || "https://leaflock-route-runner.onrender.com/";
await page.goto(url, {
  waitUntil: "networkidle",
  timeout: 120000,
});
await page.waitForTimeout(4000);

const audit = await page.evaluate(() => ({
  title: document.title,
  stops: document.querySelectorAll(".stop-item").length,
  mapHeight: document.getElementById("map")?.offsetHeight || 0,
  hasLeaflet: typeof L !== "undefined",
  hasTailwind: !!document.querySelector("[class*='bg-emerald']"),
  swControlled: !!navigator.serviceWorker?.controller,
}));

let routeOk = false;
try {
  routeOk = await page.evaluate(async () => {
    const r = await fetch(
      "https://router.project-osrm.org/route/v1/driving/153.0251,-27.4698;153.0175,-27.4740?overview=false"
    );
    return r.ok;
  });
} catch (e) {
  errors.push(`osrm:${e.message}`);
}

try {
  await page.getByRole("button", { name: /Begin Delivery/i }).click({ timeout: 8000 });
  await page.waitForTimeout(6000);
} catch (e) {
  errors.push(`begin:${e.message}`);
}

const afterNav = await page.evaluate(() => ({
  navPanelHidden: document.getElementById("panel-3")?.classList.contains("hidden"),
  routeInfo: document.getElementById("route-info")?.textContent?.trim() || "",
  polyline: !!document.querySelector("path.leaflet-interactive"),
  totalDistance: document.getElementById("total-distance")?.textContent || "",
}));

console.log(JSON.stringify({ audit, routeOk, afterNav, errors }, null, 2));
await browser.close();