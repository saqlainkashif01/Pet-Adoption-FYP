function validEmail(input) {
  if (typeof input !== 'string') return false;
  const value = input.trim();
  if (value.length > 254) return false;
  return /^[a-zA-Z0-9]+(?:\.[a-zA-Z0-9]+)*(?:\+[a-zA-Z0-9]+)?@gmail\.com$/i.test(value);
}
module.exports = validEmail;
