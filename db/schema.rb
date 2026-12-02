# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_02_013245) do
  create_table "push_deliveries", force: :cascade do |t|
    t.integer "push_subscription_id", null: false
    t.string "title", null: false
    t.string "receipt_token"
    t.datetime "accepted_at"
    t.datetime "received_at"
    t.datetime "shown_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "reminder_id"
    t.index ["push_subscription_id"], name: "index_push_deliveries_on_push_subscription_id"
    t.index ["receipt_token"], name: "index_push_deliveries_on_receipt_token", unique: true
    t.index ["reminder_id"], name: "index_push_deliveries_on_reminder_id"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "endpoint", null: false
    t.string "p256dh_key", null: false
    t.string "auth_key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "reminder_completions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "reminder_id", null: false
    t.string "text", null: false
    t.string "note_path", null: false
    t.string "heading"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "block_id"
    t.index ["reminder_id"], name: "index_reminder_completions_on_reminder_id"
    t.index ["user_id", "created_at"], name: "index_reminder_completions_on_user_id_and_created_at"
  end

  create_table "reminders", force: :cascade do |t|
    t.string "note_path", null: false
    t.string "line", null: false
    t.string "directive", null: false
    t.datetime "remind_at"
    t.datetime "notified_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "heading"
    t.datetime "missing_since"
    t.datetime "completed_at"
    t.text "notes"
    t.date "ends_on"
    t.date "starts_on"
    t.datetime "undoable_until"
    t.datetime "undo_remind_at"
    t.datetime "undo_notified_at"
    t.string "block_id"
    t.index ["block_id"], name: "index_reminders_on_block_id", unique: true
    t.index ["remind_at"], name: "index_reminders_on_remind_at"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.json "note_folders", default: [], null: false
    t.integer "overdue_after_hours", default: 24, null: false
    t.string "reminders_note"
    t.string "api_token"
    t.json "ignored_folders", default: [], null: false
    t.string "reminder_filter", default: "all", null: false
    t.index ["api_token"], name: "index_users_on_api_token", unique: true
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "push_deliveries", "push_subscriptions"
  add_foreign_key "push_deliveries", "reminders", on_delete: :nullify
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "reminder_completions", "users"
  add_foreign_key "sessions", "users"
end
