class CreateMediaItems < ActiveRecord::Migration[8.1]
  def change
    create_table :media_items do |t|
      t.string :url
      t.string :format
      t.string :title
      t.string :status
      t.integer :progress

      t.timestamps
    end
  end
end
