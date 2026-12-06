import { readFile } from 'node:fs/promises';

export const readReport = (path) => readFile(path);
export const putReport = (url, options) => fetch(url, options);
export const writeOut = (text) => process.stdout.write(`${text}\n`);
export const writeError = (text) => process.stderr.write(`${text}\n`);
