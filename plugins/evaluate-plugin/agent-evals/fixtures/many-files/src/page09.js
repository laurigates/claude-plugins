import { getUser, getUserName } from "./api.js";

export const load09 = async (id) => {
  const user = await getUser(id);
  return { user, name: getUserName(user), again: () => getUser(id) };
};
