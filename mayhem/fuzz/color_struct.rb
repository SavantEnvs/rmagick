# Colour / geometry string parsing and the C++ Struct converters: Pixel.from_color, Pixel.from_hsla,
# Geometry.from_s, Image#change_geometry, Color#to_s / Font#to_s with members of any type.
def fuzz_one(s)
  b = FZ::Bytes.new(s)
  case b.u8 % 7
  when 0
    p = Magick::Pixel.from_color(b.rest)
    [p.to_color, p.to_hsla, p.to_s]
  when 1
    Magick::Geometry.from_s(b.rest).to_s
  when 2
    img = Magick::Image.new(16, 16)
    img.change_geometry(b.rest) { |c, r, i| [c, r, i] }
  when 3
    Magick::Color.new(b.value, b.value, b.value).to_s
  when 4
    Magick::Font.new(*Array.new(9) { b.value }).to_s
  when 5
    Magick::Pixel.from_hsla(b.value, b.value, b.value, b.value).to_s
  when 6
    t = Magick::TypeMetric.new(*Array.new(9) { b.value })
    t.to_s
  end
rescue StandardError
  nil
ensure
  FZ.destroy(img) if img
end
