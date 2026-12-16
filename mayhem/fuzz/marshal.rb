# Deserializers: Image._load (Marshal's DumpedImage header + image blob) and the marshal_load methods
# of Image, Pixel and Draw, fed fuzz-built values of any type, plus a Marshal round trip.
DRAW_KEYS = %w[affine gravity fill stroke stroke_width fill_pattern stroke_pattern stroke_antialias
               text_antialias decorate geometry primitives pattern font family style stretch weight
               encoding density undercolor clip_mask].freeze

def fuzz_draw_hash(b)
  h = {}
  (b.u8 % 12).times do
    k = b.pick(DRAW_KEYS)
    h[b.u8.odd? ? k.to_sym : k] = b.value
  end
  h
end

def fuzz_one(s)
  b = FZ::Bytes.new(s)
  objs = []
  case b.u8 % 6
  when 0
    objs << Magick::Image._load(b.rest)
  when 1
    img = Magick::Image.allocate
    objs << img
    img.marshal_load(b.u8.odd? ? b.value : { 'blob' => b.rest })
  when 2
    Magick::Pixel.allocate.marshal_load(b.u8.odd? ? b.value : { red: b.value, green: b.value, blue: b.value, alpha: b.value })
  when 3
    d = Magick::Draw.new
    d.marshal_load(b.u8.odd? ? b.value : fuzz_draw_hash(b))
    d.dup
    Marshal.load(Marshal.dump(d))
  when 4
    img = Magick::Image.from_blob(b.rest).first
    objs << img
    objs << Marshal.load(Marshal.dump(img)) if img
  when 5
    p = Magick::Pixel.new(b.u16, b.u16, b.u16, b.u16)
    Marshal.load(Marshal.dump(p)).to_s
  end
rescue StandardError
  nil
ensure
  FZ.destroy(objs.compact) if objs
end
