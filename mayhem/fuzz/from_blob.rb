# Magick::Image.from_blob: decode an image blob (format sniffed from the bytes), then read it back.
def fuzz_one(s)
  imgs = Magick::Image.from_blob(s)
  imgs.each do |img|
    [img.columns, img.rows, img.format, img.inspect]
    img.properties
    begin
      img.to_blob
    rescue StandardError
      nil
    end
  end
rescue StandardError
  nil
ensure
  FZ.destroy(imgs) if imgs
end
