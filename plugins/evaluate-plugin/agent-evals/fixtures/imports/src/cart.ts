import { money } from "./utils/format";
import { formatter } from "./utils/formatter";

export const label = (cents: number) => `${formatter}: ${money(cents)}`;
export const lazy = () => import("./utils/format");
