export const euros = (cents) => `${(cents / 100).toFixed(2)} €`;
export const plural = (n, word) => (n === 1 ? `${n} ${word}` : `${n} ${word}`);
