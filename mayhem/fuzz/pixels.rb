# Pixel I/O on a small image: get/store/export/import pixels, constitute and dispatch, with
# fuzz-chosen (possibly negative or huge) regions, map strings and storage types.
MAPS = %w[RGB RGBA I CMYK BGRP A RGBO K].freeze

def fuzz_map(b) = b.u8.odd? ? b.pick(MAPS) : b.str(8)

# Methods that build a Ruby array of cols*rows*map entries before ImageMagick checks the region:
# keep those regions small so the harness does not just exhaust memory.
def small(v) = v.clamp(-64, 256)

def fuzz_one(s)
  b = FZ::Bytes.new(s)
  img = Magick::Image.new(8, 8)
  objs = [img]
  x = b.dim
  y = b.dim
  c = b.dim
  r = b.dim
  case b.u8 % 8
  when 0
    img.get_pixels(x, y, c, r)
  when 1
    pixels = Array.new(b.u8 % 80) { b.u8 == 0 ? b.value : Magick::Pixel.new(b.u16, b.u16, b.u16, b.u16) }
    img.store_pixels(x, y, c, r, pixels)
    img.get_pixels(0, 0, 8, 8)
  when 2
    img.export_pixels(x, y, small(c), small(r), fuzz_map(b))
  when 3
    img.export_pixels_to_str(x, y, small(c), small(r), fuzz_map(b), b.pick(Magick::StorageType.values))
  when 4
    map = fuzz_map(b)
    type = b.pick(Magick::StorageType.values)
    data = b.u8.odd? ? b.rest : Array.new(b.u8) { b.u16 }
    img.import_pixels(x, y, small(c), small(r), map, data, type)
  when 5
    map = fuzz_map(b)
    data = Array.new(b.u8 * 2) { b.u8.odd? ? b.u16 : b.float }
    objs << Magick::Image.constitute(small(c), small(r), map, data)
  when 6
    img.dispatch(x, y, small(c), small(r), fuzz_map(b), b.u8.odd?)
  when 7
    img.pixel_color(x, y, Magick::Pixel.new(b.u16, b.u16, b.u16, b.u16))
    img.pixel_color(x, y)
  end
rescue StandardError
  nil
ensure
  FZ.destroy(objs) if objs
end
