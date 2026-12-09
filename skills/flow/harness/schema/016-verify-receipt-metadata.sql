-- Harness schema - migration 016 (flow-owned).
-- Store ordering and cycle metadata for newly rolled-up receipts.
-- Existing rows remain NULL; do not rewind cursors or backfill from logs.

ALTER TABLE verify_receipt ADD COLUMN epoch_s INTEGER;
ALTER TABLE verify_receipt ADD COLUMN cycle_id TEXT;

INSERT INTO schema_version (version) VALUES (16);
