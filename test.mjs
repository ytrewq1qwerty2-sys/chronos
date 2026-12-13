import { preview } from "vite";
import { chromium, webkit } from "playwright";
import assert from "node:assert/strict";
import { mkdirSync } from "node:fs";
const engine = process.env.WEBKIT ? webkit : chromium;
const browser = await engine.launch({
  executablePath: process.env.BROWSER_PATH,
  args: engine === chromium ? ["--enable-unsafe-swiftshader"] : [],
});
const dir = "output/playwright/" + engine.name();
mkdirSync(dir, { recursive: true });
const server = process.env.URL
  ? null
  : await preview({
      base: "/chronos/",
      preview: { host: "127.0.0.1", port: 0 },
    });
const url = process.env.URL || server.resolvedUrls.local[0];
console.log(url);
try {
  const ctx = await browser.newContext({
    viewport: { width: 393, height: 852 },
    hasTouch: true,
  });
  const p = await ctx.newPage();
  const errors = [];
  p.on("requestfailed",request=>console.log("Failed:",request.url(),request.failure()));
  p.on("pageerror", (e) => {
    errors.push(e);
    console.log(e);
  });
  p.on("console", (e) => {
    if (e.type() === "error") console.log(e.text());
  });
  p.setDefaultTimeout(12000);
  const click = (name) =>
    p.getByRole("button", { name, exact: true }).last().click();
  const shot = async (n) => {
    await p.waitForTimeout(700);
    await p.screenshot({ path: dir + "/" + n + ".jpg", quality: 90 });
    console.log(n);
  };
  await p.addInitScript(() => {
    window.audioStarts = [];
    const original = AudioBufferSourceNode.prototype.start;
    AudioBufferSourceNode.prototype.start = function (...args) {
      if (!this.loop)
        window.audioStarts.push([
          this.context.state,
          this.buffer.duration,
          args[1],
        ]);
      return original.apply(this, args);
    };
  });
  await p.goto(url);
  await p.getByText("Погрузиться").waitFor();
  await shot("home");
  assert.ok(
    await p.evaluate(
      () =>
        getComputedStyle(
          document.querySelector(".home"),
          "::before",
        ).backgroundImage.includes("/chronos/cover.jpg") ||
        getComputedStyle(
          document.querySelector(".home"),
          "::before",
        ).backgroundImage.includes(location.origin + "/cover.jpg"),
    ),
  );
  await p.setViewportSize({ width: 320, height: 568 });
  await shot("compact");
  assert.ok(
    await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth),
  );
  await p.setViewportSize({ width: 1400, height: 850 });
  await shot("desktop");
  await p.setViewportSize({ width: 393, height: 852 });
  await click("Подробнее");
  await shot("intro");
  await click("Закрыть");
  await click("Настройки");
  await shot("settings");
  await click("Закрыть");
  await click("Библиотека");
  await shot("library");
  await click("Закрыть");
  await click("Архив");
  await shot("archive");
  await p.locator(".entry").first().click();
  await click("Сохранить");
  await shot("document");
  await click("Закрыть");
  await click("Сохранённое");
  await shot("saved");
  await click("Закрыть");
  await click("Погрузиться");
  await p.getByLabel("Пауза").waitFor();
  await shot("scene");
  await p.waitForFunction(() =>
    window.audioStarts.some(([state, d]) => state === "running" && d > 7),
  );
  await click("Пауза");
  const range = p.getByLabel("Время", { exact: true });
  const t = await range.inputValue();
  await p.waitForTimeout(450);
  assert.equal(await range.inputValue(), t);
  await click("Следующая глава");
  await shot("mourning");
  assert.equal(+(await range.inputValue()), 30);
  await range.fill("46");
  assert.equal(+(await range.inputValue()), 46);
  await shot("seek");
  await range.fill("52");
  await shot("insert");
  await click("Скорость");
  await click("Следующая глава");
  await shot("park");
  await click("Свободная прогулка");
  await shot("walk");
  await p.keyboard.down("w");
  await p.waitForTimeout(900);
  await p.keyboard.up("w");
  await p.locator(".stage-point:visible").first().click();
  await shot("point");
  await click("Закрыть");
  await p.setViewportSize({ width: 852, height: 393 });
  await shot("landscape");
  await click("К рассказу");
  await click("Следующая глава");
  await shot("memory");
  await click("Возвращение");
  await shot("chapters");
  await click("Закрыть");
  await click("Выйти");
  await p.evaluate(() => navigator.serviceWorker.ready.then(() => true));
  await p.waitForFunction(() => !!navigator.serviceWorker.controller);
  if (server) {
    await server.close();
  } else await ctx.setOffline(true);
  await p.reload({ waitUntil: "domcontentloaded" });
  await p.getByText(/Продолжить/).click();
  await p.getByLabel("Пауза").waitFor();
  assert.ok(+(await range.inputValue()) >= 90);
  await p.waitForFunction(() => window.audioStarts.length > 0);
  await shot("offline");
  assert.deepEqual(errors, []);
} finally {
  if (server?.httpServer.listening) await server.close();
  await browser.close();
}
