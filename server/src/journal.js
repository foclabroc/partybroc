// Dernières lignes du journal du serveur, pour la page /admin (en mémoire seulement).
import util from 'node:util';

const lines = [];
for (const level of ['log', 'warn', 'error']) {
  const orig = console[level].bind(console);
  console[level] = (...args) => {
    lines.push({ at: Date.now(), level, text: util.format(...args).slice(0, 1500) });
    if (lines.length > 400) lines.shift();
    orig(...args);
  };
}
export const journal = (n = 200, onlyErrors = false) => lines.filter((l) => !onlyErrors || l.level !== 'log').slice(-n).reverse();
