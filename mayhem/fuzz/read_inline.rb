# Magick::Image.read_inline: base64 / data-URI image content. The first byte picks how the rest is
# presented: as-is, behind a data: prefix, or base64-encoded behind a data: prefix (so the decoded
# bytes reach the image decoder).
def fuzz_one(s)
  b = FZ::Bytes.new(s)
  mode = b.u8 % 3
  rest = b.rest
  content = case mode
            when 0 then rest
            when 1 then "data:image/gif;base64,#{rest}"
            else "data:image/png;base64,#{[rest].pack('m0')}"
            end
  imgs = Magick::Image.read_inline(content)
  Array(imgs).each { |i| [i.columns, i.rows, i.format] }
rescue StandardError
  nil
ensure
  FZ.destroy(Array(imgs)) if imgs
end
