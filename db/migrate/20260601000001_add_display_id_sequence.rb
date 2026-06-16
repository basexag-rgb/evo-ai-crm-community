# frozen_string_literal: true

class AddDisplayIdSequence < ActiveRecord::Migration[7.1]
  def up
    # Create a dedicated sequence for conversation display_ids to
    # eliminate the race condition in Conversation#ensure_display_id
    # which used MAX(display_id) + 1 — not thread-safe under concurrency.
    execute <<-SQL
      CREATE SEQUENCE IF NOT EXISTS conversation_display_id_seq
        START WITH 1
        INCREMENT BY 1
        NO MINVALUE
        NO MAXVALUE
        CACHE 1;
    SQL

    # Prime the sequence from the current max display_id so existing
    # records are honoured and there is no gap in the sequence.
    max_id = execute("SELECT COALESCE(MAX(display_id), 0) FROM conversations;").first['coalesce'].to_i
    execute "SELECT setval('conversation_display_id_seq', #{max_id});" if max_id > 0
  end

  def down
    execute 'DROP SEQUENCE IF EXISTS conversation_display_id_seq;'
  end
end
