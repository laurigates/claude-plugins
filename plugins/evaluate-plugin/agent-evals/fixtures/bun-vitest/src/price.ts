export const withVat = (net: number, rate = 0.255): number =>
  Math.round(net * (1 + rate) * 100) / 100;

export const isSale = (now: Date): boolean => now.getUTCMonth() === 10;
