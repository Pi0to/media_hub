json.extract! media_item, :id, :url, :format, :title, :status, :progress, :created_at, :updated_at
json.url media_item_url(media_item, format: :json)
