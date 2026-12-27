-- The first version of Mustard's database. Both apps run these files, in order, and nothing else creates tables.
-- A statement ends at an unindented line that ends with ";". Times are milliseconds since 1970.

CREATE TABLE conversation (
  rowid INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  project_id TEXT,
  title TEXT NOT NULL,
  head_id TEXT,
  provider TEXT,
  model TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
) STRICT;

CREATE UNIQUE INDEX conversation_id ON conversation(id);

CREATE INDEX conversation_by_time ON conversation(updated_at);

CREATE TABLE message (
  rowid INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  conversation_id TEXT NOT NULL REFERENCES conversation(id) ON DELETE CASCADE,
  parent_id TEXT REFERENCES message(id),
  role TEXT NOT NULL CHECK (role IN ('user','assistant','tool')),
  body TEXT NOT NULL,
  state TEXT NOT NULL CHECK (state IN ('done','streaming','stopped','failed')),
  error_code TEXT,
  provider TEXT,
  model TEXT,
  served_by TEXT,
  input_tokens INTEGER,
  output_tokens INTEGER,
  citations TEXT,
  created_at INTEGER NOT NULL
) STRICT;

CREATE UNIQUE INDEX message_id ON message(id);

CREATE INDEX message_by_parent ON message(parent_id);

CREATE INDEX message_by_conversation ON message(conversation_id, created_at);

CREATE TABLE draft (
  id TEXT NOT NULL PRIMARY KEY,
  body TEXT NOT NULL,
  updated_at INTEGER NOT NULL
) STRICT;

CREATE TABLE attachment (
  id TEXT NOT NULL PRIMARY KEY,
  message_id TEXT REFERENCES message(id) ON DELETE CASCADE,
  draft_id TEXT,
  name TEXT NOT NULL,
  mime TEXT NOT NULL,
  size INTEGER NOT NULL,
  created_at INTEGER NOT NULL
) STRICT;

CREATE INDEX attachment_by_message ON attachment(message_id);

CREATE INDEX attachment_by_draft ON attachment(draft_id);

CREATE TABLE attachment_chunk (
  attachment_id TEXT NOT NULL REFERENCES attachment(id) ON DELETE CASCADE,
  seq INTEGER NOT NULL,
  data BLOB NOT NULL,
  PRIMARY KEY (attachment_id, seq)
) STRICT;

CREATE TABLE setting (
  key TEXT NOT NULL PRIMARY KEY,
  value TEXT NOT NULL
) STRICT;

CREATE TABLE problem (
  rowid INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  code TEXT NOT NULL,
  provider TEXT,
  created_at INTEGER NOT NULL,
  solved_at INTEGER
) STRICT;

CREATE UNIQUE INDEX problem_id ON problem(id);

-- What sync will send later. A delete leaves only the record's ID, never its text.
CREATE TABLE change (
  seq INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL,
  record_id TEXT NOT NULL,
  op TEXT NOT NULL CHECK (op IN ('put','delete')),
  at INTEGER NOT NULL
) STRICT;

CREATE UNIQUE INDEX change_record ON change(kind, record_id);

CREATE TRIGGER conversation_put_i AFTER INSERT ON conversation BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('conversation', new.id, 'put', new.updated_at);
END;

CREATE TRIGGER conversation_put_u AFTER UPDATE ON conversation BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('conversation', new.id, 'put', new.updated_at);
END;

CREATE TRIGGER conversation_gone AFTER DELETE ON conversation BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('conversation', old.id, 'delete', CAST(unixepoch('subsec') * 1000 AS INTEGER));
END;

CREATE TRIGGER message_put_i AFTER INSERT ON message BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('message', new.id, 'put', new.created_at);
END;

CREATE TRIGGER message_put_u AFTER UPDATE ON message BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('message', new.id, 'put', CAST(unixepoch('subsec') * 1000 AS INTEGER));
END;

CREATE TRIGGER message_gone AFTER DELETE ON message BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('message', old.id, 'delete', CAST(unixepoch('subsec') * 1000 AS INTEGER));
END;

CREATE TRIGGER attachment_put_i AFTER INSERT ON attachment BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('attachment', new.id, 'put', new.created_at);
END;

CREATE TRIGGER attachment_put_u AFTER UPDATE ON attachment BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('attachment', new.id, 'put', CAST(unixepoch('subsec') * 1000 AS INTEGER));
END;

CREATE TRIGGER attachment_gone AFTER DELETE ON attachment BEGIN
  INSERT OR REPLACE INTO change(kind, record_id, op, at) VALUES ('attachment', old.id, 'delete', CAST(unixepoch('subsec') * 1000 AS INTEGER));
END;

CREATE VIRTUAL TABLE message_fts USING fts5(body, content='message', content_rowid='rowid', tokenize="unicode61 remove_diacritics 2");

CREATE TRIGGER message_fts_i AFTER INSERT ON message BEGIN
  INSERT INTO message_fts(rowid, body) VALUES (new.rowid, new.body);
END;

CREATE TRIGGER message_fts_d AFTER DELETE ON message BEGIN
  INSERT INTO message_fts(message_fts, rowid, body) VALUES ('delete', old.rowid, old.body);
END;

CREATE TRIGGER message_fts_u AFTER UPDATE OF body ON message BEGIN
  INSERT INTO message_fts(message_fts, rowid, body) VALUES ('delete', old.rowid, old.body);
  INSERT INTO message_fts(rowid, body) VALUES (new.rowid, new.body);
END;

CREATE VIRTUAL TABLE title_fts USING fts5(title, content='conversation', content_rowid='rowid', tokenize="unicode61 remove_diacritics 2");

CREATE TRIGGER title_fts_i AFTER INSERT ON conversation BEGIN
  INSERT INTO title_fts(rowid, title) VALUES (new.rowid, new.title);
END;

CREATE TRIGGER title_fts_d AFTER DELETE ON conversation BEGIN
  INSERT INTO title_fts(title_fts, rowid, title) VALUES ('delete', old.rowid, old.title);
END;

CREATE TRIGGER title_fts_u AFTER UPDATE OF title ON conversation BEGIN
  INSERT INTO title_fts(title_fts, rowid, title) VALUES ('delete', old.rowid, old.title);
  INSERT INTO title_fts(rowid, title) VALUES (new.rowid, new.title);
END;

INSERT INTO message_fts(message_fts, rank) VALUES ('secure-delete', 1);

INSERT INTO title_fts(title_fts, rank) VALUES ('secure-delete', 1);
