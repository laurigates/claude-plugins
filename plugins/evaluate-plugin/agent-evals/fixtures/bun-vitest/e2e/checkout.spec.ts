import { expect, test } from "@playwright/test";

test("checkout shows the total", async ({ page }) => {
  await page.goto("http://localhost:3000/checkout");
  await expect(page.getByText("125.50")).toBeVisible();
});
