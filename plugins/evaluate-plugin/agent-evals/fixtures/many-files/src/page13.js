import { getUser, getUserName } from "./api.js";

export const load13 = async (id) => {
  const user = await getUser(id);
  return { user, name: getUserName(user), again: () => getUser(id) };
};
