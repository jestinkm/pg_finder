const ROLES = Object.freeze({
  USER: 'user',
  OWNER: 'owner',
});

const ALL_ROLES = Object.freeze(Object.values(ROLES));

module.exports = {
  ROLES,
  ALL_ROLES,
};
