import { isSale, withVat } from "@shop/price";

describe("price", () => {
  it("adds the default VAT", () => expect(withVat(100)).toBe(125.5));
  it("adds a given VAT", () => expect(withVat(100, 0.1)).toBe(110));
  it("has a sale in November", () => {
    vi.useFakeTimers({ now: new Date("2026-11-05T00:00:00Z") });
    expect(isSale(new Date())).toBe(true);
    vi.useRealTimers();
  });
  it("has no sale in June", () => expect(isSale(new Date("2026-06-05"))).toBe(false));
});
