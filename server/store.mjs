import { createHash, randomBytes, randomUUID, scrypt, timingSafeEqual } from 'node:crypto';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { promisify } from 'node:util';

const derivePassword = promisify(scrypt);
const scryptOptions = { N: 131072, r: 8, p: 1, maxmem: 160 * 1024 * 1024 };
const dummySalt = randomBytes(16);
const dummyDigest = randomBytes(32);
const schemaVersion = 2;
const maxAiThreadsPerAccount = 50;
const maxAiMessagesPerThread = 200;
const aiThreadIdPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
export const sessionLifetime = 7 * 24 * 60 * 60;

export function databasePath() {
  return process.env.FINANCE_SYNC_DB || '/data/finance-sync.sqlite3';
}

export function usernameValid(username) {
  return typeof username === 'string' && /^[a-zA-Z0-9._-]{1,64}$/.test(username);
}

export function passwordValid(password) {
  return typeof password === 'string' &&
    Buffer.byteLength(password, 'utf8') >= 12 &&
    Buffer.byteLength(password, 'utf8') <= 256;
}

function sha256(value) {
  return createHash('sha256').update(value).digest('hex');
}

function transaction(database, mode, action) {
  database.exec(mode);
  try {
    const result = action();
    database.exec('COMMIT');
    return result;
  } catch (error) {
    database.exec('ROLLBACK');
    throw error;
  }
}

function migrate(database) {
  transaction(database, 'BEGIN IMMEDIATE', () => {
    const { user_version: version } = database.prepare('PRAGMA user_version').get();
    if (version === schemaVersion) return;
    if (version < 0 || version > schemaVersion) {
      throw new Error('Unsupported sync database schema version.');
    }
    if (version === 0) {
      const legacy = database.prepare(
        "SELECT 1 FROM sqlite_schema WHERE type = 'table' AND name = 'account'",
      ).get();
      if (legacy) {
        database.exec(`
          ALTER TABLE account RENAME TO legacy_account;
          ALTER TABLE sessions RENAME TO legacy_sessions;
          ALTER TABLE ledger RENAME TO legacy_ledger;
          ALTER TABLE operations RENAME TO legacy_operations;
        `);
      }
      database.exec(`
        CREATE TABLE account (
          id INTEGER PRIMARY KEY,
          username TEXT NOT NULL COLLATE NOCASE UNIQUE,
          salt BLOB NOT NULL,
          digest BLOB NOT NULL
        );
        CREATE TABLE sessions (
          token_hash TEXT PRIMARY KEY,
          account_id INTEGER NOT NULL REFERENCES account(id),
          expires INTEGER NOT NULL
        ) WITHOUT ROWID;
        CREATE INDEX sessions_account ON sessions(account_id);
        CREATE INDEX sessions_expires ON sessions(expires);
        CREATE TABLE ledger (
          id INTEGER PRIMARY KEY REFERENCES account(id),
          revision INTEGER NOT NULL DEFAULT 0,
          snapshot TEXT
        );
        CREATE TABLE operations (
          account_id INTEGER NOT NULL REFERENCES account(id),
          id TEXT NOT NULL,
          fingerprint TEXT NOT NULL,
          revision INTEGER NOT NULL,
          PRIMARY KEY (account_id, id)
        ) WITHOUT ROWID;
      `);
      if (legacy) {
        const owner = database.prepare('SELECT id FROM legacy_account WHERE id = 1').get();
        if (owner) {
          database.exec(`
            INSERT INTO account SELECT id, username, salt, digest FROM legacy_account;
            INSERT INTO ledger SELECT id, revision, snapshot FROM legacy_ledger;
            INSERT INTO sessions SELECT token_hash, 1, expires FROM legacy_sessions;
            INSERT INTO operations SELECT 1, id, fingerprint, revision FROM legacy_operations;
          `);
          if (!database.prepare('SELECT 1 FROM ledger WHERE id = 1').get()) {
            throw new Error('The previous account is missing its ledger.');
          }
        } else {
          const hasOwnerlessData = database.prepare(`
            SELECT EXISTS(SELECT 1 FROM legacy_ledger WHERE revision != 0 OR snapshot IS NOT NULL)
              OR EXISTS(SELECT 1 FROM legacy_sessions)
              OR EXISTS(SELECT 1 FROM legacy_operations) AS found
          `).get().found;
          if (hasOwnerlessData) throw new Error('The previous ledger data has no account.');
        }
        database.exec(`
          DROP TABLE legacy_operations;
          DROP TABLE legacy_sessions;
          DROP TABLE legacy_ledger;
          DROP TABLE legacy_account;
        `);
      }
    }
    if (version < 2) {
      database.exec(`
        CREATE TABLE ai_threads (
          id TEXT PRIMARY KEY,
          account_id INTEGER NOT NULL REFERENCES account(id),
          title TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          last_revision INTEGER,
          last_as_of TEXT
        ) WITHOUT ROWID;
        CREATE INDEX ai_threads_account_updated ON ai_threads(account_id, updated_at DESC, id DESC);
        CREATE TABLE ai_messages (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          thread_id TEXT NOT NULL REFERENCES ai_threads(id) ON DELETE CASCADE,
          account_id INTEGER NOT NULL REFERENCES account(id),
          role TEXT NOT NULL CHECK (role IN ('user', 'assistant')),
          content TEXT NOT NULL,
          refusal_reason TEXT,
          created_at INTEGER NOT NULL
        );
        CREATE INDEX ai_messages_thread_id ON ai_messages(thread_id, id);
      `);
    }
    database.exec(`PRAGMA user_version = ${schemaVersion}`);
  });
}

export function openStore(filename = databasePath(), { maxAccounts = 128 } = {}) {
  if (filename !== ':memory:') mkdirSync(dirname(filename), { recursive: true, mode: 0o700 });
  const database = new DatabaseSync(filename);
  try {
    database.exec(`
      PRAGMA busy_timeout = 5000;
      PRAGMA journal_mode = WAL;
      PRAGMA synchronous = FULL;
      PRAGMA foreign_keys = ON;
    `);
    migrate(database);
  } catch (error) {
    database.close();
    throw error;
  }

  const writeTransaction = (action) => transaction(database, 'BEGIN IMMEDIATE', action);
  const account = database.prepare(
    'SELECT CAST(id AS TEXT) AS accountId, salt, digest FROM account WHERE username = ?',
  );
  const countAccounts = database.prepare('SELECT count(*) AS count FROM account');
  const insertAccount = database.prepare(
    'INSERT INTO account (username, salt, digest) VALUES (?, ?, ?) RETURNING CAST(id AS TEXT) AS accountId',
  );
  const updatePassword = database.prepare('UPDATE account SET salt = ?, digest = ? WHERE id = ?');
  const createLedger = database.prepare('INSERT INTO ledger (id) VALUES (?)');
  const readLedger = database.prepare('SELECT revision, snapshot FROM ledger WHERE id = ?');
  const readRevision = database.prepare('SELECT revision FROM ledger WHERE id = ?');
  const updateLedger = database.prepare(
    'UPDATE ledger SET revision = ?, snapshot = ? WHERE id = ? AND revision = ?',
  );
  const readOperation = database.prepare(
    'SELECT fingerprint, revision FROM operations WHERE account_id = ? AND id = ?',
  );
  const recordOperation = database.prepare(
    'INSERT INTO operations (account_id, id, fingerprint, revision) VALUES (?, ?, ?, ?)',
  );
  const createSession = database.prepare('INSERT INTO sessions (token_hash, account_id, expires) VALUES (?, ?, ?)');
  const readSession = database.prepare(`
    SELECT CAST(account.id AS TEXT) AS accountId, account.username
    FROM sessions JOIN account ON account.id = sessions.account_id
    WHERE token_hash = ? AND expires > ?
  `);
  const purgeSessions = database.prepare('DELETE FROM sessions WHERE expires <= ?');
  const deleteSession = database.prepare('DELETE FROM sessions WHERE token_hash = ?');
  const revokeAccountSessions = database.prepare('DELETE FROM sessions WHERE account_id = ?');
  const insertAiThread = database.prepare(`
    INSERT INTO ai_threads (id, account_id, title, created_at, updated_at)
    VALUES (?, ?, ?, ?, ?)
  `);
  const listAiThreadsStmt = database.prepare(`
    SELECT id, title, created_at AS createdAt, updated_at AS updatedAt,
           last_revision AS lastRevision, last_as_of AS lastAsOf,
           (SELECT count(*) FROM ai_messages WHERE ai_messages.thread_id = ai_threads.id) AS messageCount
    FROM ai_threads
    WHERE account_id = ?
    ORDER BY updated_at DESC, id DESC
    LIMIT ?
  `);
  const readAiThreadStmt = database.prepare(`
    SELECT id, title, created_at AS createdAt, updated_at AS updatedAt,
           last_revision AS lastRevision, last_as_of AS lastAsOf,
           (SELECT count(*) FROM ai_messages WHERE ai_messages.thread_id = ai_threads.id) AS messageCount
    FROM ai_threads
    WHERE id = ? AND account_id = ?
  `);
  const readAiMessagesStmt = database.prepare(`
    SELECT id, role, content, refusal_reason AS refusalReason, created_at AS createdAt
    FROM ai_messages
    WHERE thread_id = ? AND account_id = ?
    ORDER BY id ASC
  `);
  const pruneAiThreadsStmt = database.prepare(`
    DELETE FROM ai_threads
    WHERE account_id = ? AND id NOT IN (
      SELECT id FROM ai_threads
      WHERE account_id = ?
      ORDER BY updated_at DESC, id DESC
      LIMIT ?
    )
  `);
  const insertAiMessageStmt = database.prepare(`
    INSERT INTO ai_messages (thread_id, account_id, role, content, refusal_reason, created_at)
    VALUES (?, ?, ?, ?, ?, ?)
  `);
  const countAiMessagesStmt = database.prepare(
    'SELECT count(*) AS count FROM ai_messages WHERE thread_id = ? AND account_id = ?',
  );
  const pruneAiMessagesStmt = database.prepare(`
    DELETE FROM ai_messages
    WHERE thread_id = ? AND id IN (
      SELECT id FROM ai_messages
      WHERE thread_id = ?
      ORDER BY id ASC
      LIMIT ?
    )
  `);
  const touchAiThreadStmt = database.prepare(`
    UPDATE ai_threads
    SET updated_at = ?, last_revision = ?, last_as_of = ?
    WHERE id = ? AND account_id = ?
  `);
  const deleteAiThreadStmt = database.prepare(
    'DELETE FROM ai_threads WHERE id = ? AND account_id = ?',
  );
  const clock = () => Math.floor(Date.now() / 1000);
  const normalizeTitle = (raw) => {
    const collapsed = typeof raw === 'string' ? raw.replace(/\s+/g, ' ').trim() : '';
    if (!collapsed) return '新对话';
    return [...collapsed].slice(0, 40).join('');
  };

  function startSession(accountId) {
    const token = randomBytes(32).toString('base64url');
    const now = clock();
    purgeSessions.run(now);
    createSession.run(sha256(token), accountId, now + sessionLifetime);
    return token;
  }

  function sessionFor(token) {
    return token ? readSession.get(sha256(token), clock()) : undefined;
  }

  function readOwnedLedger(token, expectedAccountId, select) {
    return transaction(database, 'BEGIN', () => {
      const current = sessionFor(token);
      if (!current) return { error: 'unauthorized' };
      if (expectedAccountId !== undefined && expectedAccountId !== current.accountId) {
        return { error: 'account_changed' };
      }
      return { ...current, ...select.get(current.accountId) };
    });
  }

  return {
    async provision(username, password) {
      if (!usernameValid(username) || !passwordValid(password)) {
        throw new Error('Use a username with 1–64 ASCII letters, digits, dots, hyphens or underscores and a password of 12–256 UTF-8 bytes.');
      }
      const salt = randomBytes(16);
      const digest = await derivePassword(password, salt, 32, scryptOptions);
      writeTransaction(() => {
        const saved = account.get(username);
        if (saved) {
          updatePassword.run(salt, digest, saved.accountId);
          revokeAccountSessions.run(saved.accountId);
          return;
        }
        const created = insertAccount.get(username, salt, digest);
        createLedger.run(created.accountId);
      });
    },

    async register(username, password) {
      if (!usernameValid(username) || !passwordValid(password)) return { error: 'invalid_credentials' };
      if (account.get(username)) return { error: 'username_taken' };
      if (countAccounts.get().count >= maxAccounts) return { error: 'registration_unavailable' };
      const salt = randomBytes(16);
      const digest = await derivePassword(password, salt, 32, scryptOptions);
      return writeTransaction(() => {
        if (account.get(username)) return { error: 'username_taken' };
        if (countAccounts.get().count >= maxAccounts) return { error: 'registration_unavailable' };
        const { accountId } = insertAccount.get(username, salt, digest);
        createLedger.run(accountId);
        return { token: startSession(accountId) };
      });
    },

    async login(username, password, expectedAccountId) {
      const saved = account.get(username);
      const digest = await derivePassword(password, saved?.salt ?? dummySalt, 32, scryptOptions);
      if (!timingSafeEqual(digest, saved?.digest ?? dummyDigest) || !saved) {
        return { error: 'invalid_credentials' };
      }
      return writeTransaction(() => {
        const current = account.get(username);
        if (!current || !timingSafeEqual(current.digest, digest) || current.accountId !== saved.accountId) {
          return { error: 'invalid_credentials' };
        }
        if (expectedAccountId !== undefined && expectedAccountId !== current.accountId) {
          return { error: 'account_changed' };
        }
        return { token: startSession(current.accountId) };
      });
    },

    logout(token, expectedAccountId) {
      return writeTransaction(() => {
        const current = sessionFor(token);
        if (!current) return {};
        if (expectedAccountId !== undefined && expectedAccountId !== current.accountId) {
          return { error: 'account_changed' };
        }
        deleteSession.run(sha256(token));
        return {};
      });
    },

    readLedger(token, expectedAccountId) {
      const row = readOwnedLedger(token, expectedAccountId, readLedger);
      if (row.error || row.snapshot === null) return row;
      return { ...row, snapshot: JSON.parse(row.snapshot) };
    },

    readLedgerRevision(token, expectedAccountId) {
      return readOwnedLedger(token, expectedAccountId, readRevision);
    },

    authorize(token, expectedAccountId) {
      const current = sessionFor(token);
      if (!current) return { error: 'unauthorized' };
      if (expectedAccountId !== current.accountId) return { error: 'account_changed' };
      return {};
    },

    writeLedger(token, expectedAccountId, { baseRevision, operationId, snapshot }) {
      const encoded = JSON.stringify(snapshot);
      const fingerprint = sha256(`${baseRevision}:${encoded}`);
      return writeTransaction(() => {
        const current = sessionFor(token);
        if (!current) return { error: 'unauthorized' };
        const { accountId } = current;
        if (expectedAccountId !== accountId) return { error: 'account_changed' };
        const previous = readOperation.get(accountId, operationId);
        if (previous) {
          return previous.fingerprint === fingerprint
            ? { revision: previous.revision }
            : { error: 'operation_reused' };
        }
        const revision = baseRevision + 1;
        const updated = updateLedger.run(revision, encoded, accountId, baseRevision);
        if (updated.changes !== 1) {
          return { error: 'revision_conflict', revision: readLedger.get(accountId).revision };
        }
        recordOperation.run(accountId, operationId, fingerprint, revision);
        return { revision };
      });
    },

    listAiThreads(accountId, { limit = maxAiThreadsPerAccount } = {}) {
      const bounded = Number.isInteger(limit) ? Math.min(Math.max(limit, 1), maxAiThreadsPerAccount) : maxAiThreadsPerAccount;
      return listAiThreadsStmt.all(accountId, bounded);
    },

    readAiThread(accountId, threadId) {
      if (typeof threadId !== 'string' || !aiThreadIdPattern.test(threadId)) return null;
      return transaction(database, 'BEGIN', () => {
        const thread = readAiThreadStmt.get(threadId, accountId);
        if (!thread) return null;
        const messages = readAiMessagesStmt.all(threadId, accountId);
        return { thread, messages };
      });
    },

    createAiThread(accountId, { id, title } = {}) {
      const threadId = id ?? randomUUID();
      if (typeof threadId !== 'string' || !aiThreadIdPattern.test(threadId)) {
        throw new Error('Invalid AI thread id.');
      }
      const normalizedTitle = normalizeTitle(title);
      const now = Date.now();
      return writeTransaction(() => {
        insertAiThread.run(threadId, accountId, normalizedTitle, now, now);
        pruneAiThreadsStmt.run(accountId, accountId, maxAiThreadsPerAccount);
        return readAiThreadStmt.get(threadId, accountId);
      });
    },

    appendAiTurn(accountId, threadId, { question, answer, refusalReason = null, revision = null, asOf = null }) {
      if (typeof threadId !== 'string' || !aiThreadIdPattern.test(threadId)) return null;
      const now = Date.now();
      return writeTransaction(() => {
        const existing = readAiThreadStmt.get(threadId, accountId);
        if (!existing) return null;
        insertAiMessageStmt.run(threadId, accountId, 'user', String(question), null, now);
        insertAiMessageStmt.run(threadId, accountId, 'assistant', String(answer), refusalReason ?? null, now);
        const { count } = countAiMessagesStmt.get(threadId, accountId);
        if (count > maxAiMessagesPerThread) {
          const excess = count - maxAiMessagesPerThread;
          const deletePairs = Math.ceil(excess / 2) * 2;
          pruneAiMessagesStmt.run(threadId, threadId, deletePairs);
        }
        touchAiThreadStmt.run(now, revision ?? null, asOf ?? null, threadId, accountId);
        return readAiThreadStmt.get(threadId, accountId);
      });
    },

    deleteAiThread(accountId, threadId) {
      if (typeof threadId !== 'string' || !aiThreadIdPattern.test(threadId)) return false;
      return writeTransaction(() => deleteAiThreadStmt.run(threadId, accountId).changes === 1);
    },

    close() {
      database.close();
    },
  };
}
