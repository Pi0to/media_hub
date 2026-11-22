require "open3"
require "tmpdir"

class MediaProcessorJob < ApplicationJob
  queue_as :default

  # Levantada quando o item é excluído enquanto o job ainda está rodando
  class ItemDeleted < StandardError; end

  # "[download]  45.3% of ~  10.00MiB at ..."  /  "[download] 100% of ..."
  PROGRESS_REGEX    = /\[download\]\s+(?<percent>\d{1,3}(?:\.\d+)?)%/
  # Cada stream baixado (vídeo, áudio) começa com "[download] Destination: ..."
  DESTINATION_REGEX = /\[download\]\s+Destination:/

  def perform(media_item_id)
    media_item = MediaItem.find_by(id: media_item_id)
    return unless media_item

    media_item.update!(status: :processing, progress: 0)

    title = nil
    Dir.mktmpdir("media_hub-") do |dir|
      run_yt_dlp(media_item, dir)
      ensure_item_exists!(media_item)
      title = attach_result(media_item, dir)
    end

    media_item.update!(title: title, status: :completed, progress: 100)
  rescue ItemDeleted
    Rails.logger.info("[MediaProcessorJob] item ##{media_item_id} excluído durante o processamento; abortado")
  rescue StandardError => e
    Rails.logger.error("[MediaProcessorJob] item ##{media_item_id}: #{e.class} - #{e.message}")
    MediaItem.find_by(id: media_item_id)&.update(status: :failed)
  end

  private

  def ensure_item_exists!(media_item)
    raise ItemDeleted unless MediaItem.exists?(media_item.id)
  end

  def run_yt_dlp(media_item, dir)
    expected_streams = media_item.audio? ? 1 : 2   # MP4 normalmente baixa vídeo + áudio separados
    stream    = 0
    last_sent = 0
    tail      = []

    Open3.popen2e(*command_for(media_item, dir)) do |stdin, output, wait_thr|
      stdin.close

      output.each_line do |line|
        line = line.strip
        tail << line
        tail.shift if tail.size > 10

        if line.match?(DESTINATION_REGEX)
          stream += 1
        elsif (match = PROGRESS_REGEX.match(line))
          percent = match[:percent].to_f
          overall = (((([stream, 1].max - 1) * 100) + percent) / expected_streams).floor.clamp(0, 99)

          # só grava/transmite quando o inteiro muda (evita centenas de broadcasts)
          if overall > last_sent
            last_sent = overall
            media_item.update!(progress: overall)

            # item apagado no meio do download: interrompe o yt-dlp
            unless MediaItem.exists?(media_item.id)
              Process.kill("TERM", wait_thr.pid) rescue nil
              raise ItemDeleted
            end
          end
        end
      end

      status = wait_thr.value
      unless status.success?
        raise "yt-dlp terminou com código #{status.exitstatus}: #{tail.last(3).join(' | ')}"
      end
    end
  end

  def command_for(media_item, dir)
    base = ["yt-dlp", "--newline", "--no-playlist", "-o", File.join(dir, "%(title)s.%(ext)s")]

    format_args =
      if media_item.audio?
        ["-x", "--audio-format", "mp3", "--audio-quality", "0"]
      else
        ["-f", "bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/b", "--merge-output-format", "mp4"]
      end

    # Array (sem shell) + "--" evitam injeção de comando via URL
    [*base, *format_args, "--", media_item.url]
  end

  def attach_result(media_item, dir)
    path = Dir.children(dir)
              .reject { |name| name.end_with?(".part", ".ytdl") }
              .map    { |name| File.join(dir, name) }
              .max_by { |file| File.size(file) }

    raise "Nenhum arquivo foi gerado pelo yt-dlp" unless path

    File.open(path, "rb") do |io|
      media_item.file.attach(io: io, filename: File.basename(path))
    end

    File.basename(path, ".*")
  end
end
