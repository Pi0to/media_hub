class MediaItem < ApplicationRecord
  FORMATS = %w[mp4 mp3].freeze

  has_one_attached :file

  enum :status, {
    pending:    "pending",
    processing: "processing",
    completed:  "completed",
    failed:     "failed"
  }, default: :pending

  attribute :progress, :integer, default: 0
  normalizes :url, with: ->(url) { url.strip }

  validates :url, presence: true
  validates :format, inclusion: { in: FORMATS }
  validates :progress, numericality: { only_integer: true, in: 0..100 }
  validate  :url_must_be_http, if: -> { url.present? }

  after_create_commit  :enqueue_processing
  after_update_commit  -> { broadcast_replace_to "media_items_#{visitor_token}" }
  after_destroy_commit -> { broadcast_remove_to "media_items_#{visitor_token}" }

  def audio? = format == "mp3"

  private

  def enqueue_processing
    MediaProcessorJob.perform_later(id)
  end

  def url_must_be_http
    uri = URI.parse(url)
    errors.add(:url, "precisa ser um link http(s) válido") unless uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    errors.add(:url, "não é uma URL válida")
  end
end
