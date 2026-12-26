export interface User {
  id: string;
  valid: boolean;
  width: number;
}

export const byId = (users: User[], id: string) => users.find((user) => user.id === id);
export const ids = (users: User[]) => users.map((user) => user.id);
