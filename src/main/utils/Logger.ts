import path from 'node:path';
import {
  appendFile,
  mkdirSync,
  renameSync,
  statSync,
  unlinkSync,
} from 'node:fs';
import { app } from 'electron';

const isDev = process.env.NODE_ENV === 'development';
const MAX_LOG_BYTES = 2 * 1024 * 1024;

function resolveLogsDir() {
  if (isDev) {
    return process.env.PWD ?? process.cwd();
  }
  try {
    return app.getPath('logs');
  } catch {
    return process.resourcesPath;
  }
}

let cachedLogsDir: string | null = null;
function getLogFilePath(level: 'info' | 'warn' | 'error') {
  if (!cachedLogsDir) {
    cachedLogsDir = resolveLogsDir();
    try {
      mkdirSync(cachedLogsDir, { recursive: true });
    } catch {
      // Best-effort directory creation.
    }
  }
  return path.resolve(cachedLogsDir, `${level}.log`);
}

function rotateIfOversized(filePath: string) {
  try {
    const { size } = statSync(filePath);
    if (size < MAX_LOG_BYTES) return;
    const rotatedPath = `${filePath}.1`;
    try {
      unlinkSync(rotatedPath);
    } catch {
      // Previous backup may not exist.
    }
    renameSync(filePath, rotatedPath);
  } catch {
    // Log file may not exist yet.
  }
}

const noop = () => undefined;

export class Logger {
  static doLog(level: 'info' | 'warn' | 'error', message: string) {
    const fullMessage = `${new Date().toISOString()} ${message}\n`;
    if (isDev) {
      // eslint-disable-next-line no-console
      console[level](fullMessage);
    }
    const filePath = getLogFilePath(level);
    rotateIfOversized(filePath);
    appendFile(filePath, fullMessage, 'utf8', noop);
  }

  static info(message: string) {
    this.doLog('info', message);
  }

  static warn(message: string) {
    this.doLog('warn', message);
  }

  static error(message: string) {
    this.doLog('error', message);
  }
}
