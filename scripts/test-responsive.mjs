import { chromium, devices } from "playwright";

const siteUrl = process.argv[2] || "https://leaflock-route-runner.onrender.com/";

const profiles = [
  { name: "iPhone 13", device: devices["iPhone 13"] },
  { name: "Pixel 7", device: devices["Pixel 7"] },
  { name: "iPad Mini", device: devices["iPad Mini"] },
  { name: "iPad Pro 11", device: devices["iPad Pro 11"] },
];

async function runProfile({ name, device }) {
  const results = [];
  const pass = (t, d = "") => results.push({ ok: true, t, d });
  const fail = (t, d = "") => results.push({ ok: false, t, d });

  const browser = await chromium.launch({ headless: true });
  const context = await browser.newContext({
    ...device,
    geolocation: { latitude: -27.4698, longitude: 153.0251 },
    permissions: ["geolocation"],
  });
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));

  try {
    await page.goto(siteUrl, { waitUntil: "networkidle", timeout: 120000 });
    await page.waitForTimeout(2500);

    const layout = await page.evaluate(() => {
      const app = document.getElementById("app");
      const sidebar = document.getElementById("sidebar");
      const map = document.getElementById("map");
      const appRect = app.getBoundingClientRect();
      const sideRect = sidebar.getBoundingClientRect();
      const mapRect = map.getBoundingClientRect();
      return {
        appW: appRect.width,
        appH: appRect.height,
        sideW: sideRect.width,
        sideH: sideRect.height,
        mapW: mapRect.width,
        mapH: mapRect.height,
        stacked: sideRect.top >= mapRect.top,
        flexCol: getComputedStyle(app).flexDirection === "column",
      };
    });

    layout.appW > 300 ? pass("Viewport fills screen", `${Math.round(layout.appW)}×${Math.round(layout.appH)}`) : fail("Viewport fills screen");
    layout.mapH >= 150 && layout.mapW >= 200 ? pass("Map visible", `${Math.round(layout.mapW)}×${Math.round(layout.mapH)}`) : fail("Map visible", `${Math.round(layout.mapW)}×${Math.round(layout.mapH)}`);
    layout.sideH >= 100 ? pass("Panel visible", `${Math.round(layout.sideW)}×${Math.round(layout.sideH)}`) : fail("Panel visible");

    if (device.viewport.width < 768) {
      layout.flexCol ? pass("Mobile stacked layout") : fail("Mobile stacked layout");
      layout.stacked ? pass("Panel below map") : fail("Panel below map", "side-by-side on mobile");
    } else {
      layout.sideW < layout.appW * 0.55 ? pass("Tablet/desktop split layout") : fail("Tablet/desktop split layout", `sidebar ${Math.round(layout.sideW)}px`);
    }

    const stops = await page.locator(".stop-item").count();
    stops >= 5 ? pass("Stops load", String(stops)) : fail("Stops load", String(stops));

    if (device.viewport.width < 768) {
      await page.locator("#mobile-view-btn").click();
      await page.waitForTimeout(400);
      const mapFocus = await page.evaluate(() => document.getElementById("app").classList.contains("map-focus"));
      mapFocus ? pass("Map focus toggle") : fail("Map focus toggle");

      await page.locator("#mobile-view-btn").click();
      await page.waitForTimeout(400);
    }

    await page.getByRole("button", { name: /Begin Delivery/i }).click();
    await page.waitForTimeout(7000);

    const navOk = !(await page.locator("#panel-3").evaluate((el) => el.classList.contains("hidden")));
    navOk ? pass("Navigation works") : fail("Navigation works");

    const mapAfter = await page.evaluate(() => {
      const m = document.getElementById("map");
      return { w: m.offsetWidth, h: m.offsetHeight };
    });
    mapAfter.h >= 120 ? pass("Map resizes in nav", `${mapAfter.w}×${mapAfter.h}`) : fail("Map resizes in nav");

    const tabBox = await page.locator("#tab-0").boundingBox();
    tabBox && tabBox.height >= 40 ? pass("Touch-friendly tabs", `${Math.round(tabBox.height)}px`) : fail("Touch-friendly tabs");

    errors.length === 0 ? pass("No JS errors") : fail("No JS errors", errors.join(" | "));
  } catch (e) {
    fail("Profile run", e.message);
  }

  await browser.close();
  return { name, results, failed: results.filter((r) => !r.ok).length };
}

console.log(`\n=== Responsive test: ${siteUrl} ===\n`);
let totalFail = 0;
for (const profile of profiles) {
  const { name, results, failed } = await runProfile(profile);
  console.log(`--- ${name} ---`);
  for (const r of results) console.log(`${r.ok ? "PASS" : "FAIL"}  ${r.t}${r.d ? ` — ${r.d}` : ""}`);
  console.log(`${results.length - failed}/${results.length} passed\n`);
  totalFail += failed;
}

process.exit(totalFail ? 1 : 0);