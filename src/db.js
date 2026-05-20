// DB module — main branch (clean)
const users = new Map();

function createUser(id, email, passwordHash, salt) {
  if (users.has(id)) throw new Error('User already exists');
  users.set(id, { id, email, passwordHash, salt, createdAt: new Date() });
  return users.get(id);
}

function getUser(id) {
  return users.get(id) ?? null;
}

function getUserByEmail(email) {
  return [...users.values()].find(u => u.email === email) ?? null;
}

module.exports = { createUser, getUser, getUserByEmail };
