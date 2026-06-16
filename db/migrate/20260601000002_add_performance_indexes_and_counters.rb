# frozen_string_literal: true

class AddPerformanceIndexesAndCounters < ActiveRecord::Migration[7.1]
  def up
    # --- Counter caches ---

    # Contacts: track how many conversations a contact has
    # avoids SELECT COUNT(*) on every contact listing
    add_column :contacts, :conversations_count, :integer, default: 0, null: false
    execute <<-SQL
      UPDATE contacts SET conversations_count = (
        SELECT COUNT(*) FROM conversations WHERE conversations.contact_id = contacts.id
      );
    SQL

    # Inboxes: track how many conversations an inbox has
    add_column :inboxes, :conversations_count, :integer, default: 0, null: false
    execute <<-SQL
      UPDATE inboxes SET conversations_count = (
        SELECT COUNT(*) FROM conversations WHERE conversations.inbox_id = inboxes.id
      );
    SQL

    # --- Missing indexes for common query patterns ---

    # Sidekiq / background-job lookups on conversations
    add_index :conversations, :updated_at, name: 'idx_conversations_updated_at' unless index_exists?(:conversations, :updated_at)

    # Filtering by assignee + status (already partially indexed, but adding
    # a lean covering index for the most common dashboard filter query)
    add_index :conversations, %i[assignee_id status last_activity_at],
              name: 'idx_conversations_assignee_status_laa',
              order: { last_activity_at: :desc } unless index_exists?(:conversations, %i[assignee_id status last_activity_at],
                                                                     name: 'idx_conversations_assignee_status_laa')

    # Messages: index on conversation_id + message_type for the frequently-used
    # incoming/outgoing scopes
    add_index :messages, %i[conversation_id message_type],
              name: 'idx_messages_conv_msg_type' unless index_exists?(:messages, %i[conversation_id message_type],
                                                                      name: 'idx_messages_conv_msg_type')

    # Notifications: index on primary_actor for polymorphic lookups
    add_index :notifications, %i[primary_actor_type primary_actor_id],
              name: 'idx_notifications_primary_actor' unless index_exists?(:notifications, %i[primary_actor_type primary_actor_id],
                                                                            name: 'idx_notifications_primary_actor')

    # Reporting events: index for time-series aggregations
    add_index :reporting_events, %i[account_id event_type created_at],
              name: 'idx_reporting_events_account_type_created' unless index_exists?(:reporting_events, %i[account_id event_type created_at],
                                                                                     name: 'idx_reporting_events_account_type_created')

    # Pipeline items: index for quick lookups by conversation or contact
    add_index :pipeline_items, :conversation_id, name: 'idx_pipeline_items_conversation' unless index_exists?(:pipeline_items, :conversation_id)
    add_index :pipeline_items, :contact_id, name: 'idx_pipeline_items_contact' unless index_exists?(:pipeline_items, :contact_id)
  end

  def down
    remove_column :contacts, :conversations_count if column_exists?(:contacts, :conversations_count)
    remove_column :inboxes, :conversations_count if column_exists?(:inboxes, :conversations_count)

    remove_index :conversations, name: 'idx_conversations_updated_at' if index_exists?(:conversations, name: 'idx_conversations_updated_at')
    remove_index :conversations, name: 'idx_conversations_assignee_status_laa' if index_exists?(:conversations, name: 'idx_conversations_assignee_status_laa')
    remove_index :messages, name: 'idx_messages_conv_msg_type' if index_exists?(:messages, name: 'idx_messages_conv_msg_type')
    remove_index :notifications, name: 'idx_notifications_primary_actor' if index_exists?(:notifications, name: 'idx_notifications_primary_actor')
    remove_index :reporting_events, name: 'idx_reporting_events_account_type_created' if index_exists?(:reporting_events, name: 'idx_reporting_events_account_type_created')
    remove_index :pipeline_items, name: 'idx_pipeline_items_conversation' if index_exists?(:pipeline_items, name: 'idx_pipeline_items_conversation')
    remove_index :pipeline_items, name: 'idx_pipeline_items_contact' if index_exists?(:pipeline_items, name: 'idx_pipeline_items_contact')
  end
end
