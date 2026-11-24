class AddVisitorTokenToMediaItems < ActiveRecord::Migration[8.0]
  def change
    add_column :media_items, :visitor_token, :string
    add_index :media_items, :visitor_token
  end
end
