import type { User } from "./user";

export interface Order {
  id: number;
  userId: string;
}

export const ownedBy = (orders: Order[], user: User) =>
  orders.filter((order) => order.id > 0 && order.userId === user.id);
export const video = { id: 7, hidden: false };
