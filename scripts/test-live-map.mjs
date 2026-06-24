import { chromium, devices } from "playwright";

const siteUrl = process.argv[2] || "http://localhost:3000/";

const browser = await chromium.launch({ headless: true });
const context = await browser.newContext({
  ...devices["iPhone 13"],
  geolocation: { latitude: -27.4698, longitude: 153.0251 },
  permissions: ["geolocation"],
});
const page = await context.newPage();

page.on('dialog', async d => { if (d.type() === 'confirm') await d.accept(); });

await page.goto(siteUrl, { waitUntil: "networkidle", timeout: 120000 });
await page.waitForTimeout(2500);

await page.getByRole("button", { name: /Begin Delivery/i }).click();
await page.waitForTimeout(7000);

const liveBarVisible = await page.evaluate(() => !document.getElementById('live-map-bar').classList.contains('hidden-live'));
console.log(liveBarVisible ? 'PASS Live map bar opens on nav' : 'FAIL Live map bar');

await page.locator('#live-map-bar button:has-text("Change")').click();
await page.waitForTimeout(500);
const sheetOpen = await page.evaluate(() => !document.getElementById('live-stops-sheet').classList.contains('hidden-live'));
console.log(sheetOpen ? 'PASS Live stops sheet' : 'FAIL Live stops sheet');

const upcoming = await page.locator('#live-stops-sheet-list button:has-text("Skip")').count();
console.log(upcoming >= 2 ? `PASS Upcoming stops with skip (${upcoming})` : `FAIL Upcoming stops (${upcoming})`);

await page.locator('#live-stops-sheet-list button:has-text("Next")').first().click();
await page.waitForTimeout(5000);
const rerouted = await page.locator('#live-next-label').innerText();
console.log(rerouted ? `PASS Reorder stop — next is ${rerouted}` : 'FAIL Reorder stop');

await page.locator('#live-map-bar button:has-text("Skip")').click();
await page.waitForTimeout(5000);
const afterSkip = await page.locator('.stop-item, #live-stops-sheet-list > div').count();
console.log(afterSkip >= 1 ? `PASS Skip stop (${afterSkip} remaining UI)` : 'FAIL Skip stop');

await browser.close();