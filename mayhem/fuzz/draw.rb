# Magick::Draw: MVG primitives handed to DrawImage, attribute setters, annotate text and type metrics.
# Input: <primitive>\0<annotate text>\0<setter bytes>
def fuzz_one(s)
  prim, text, setters = s.b.split("\0", 3)
  img = Magick::Image.new(32, 32)
  d = Magick::Draw.new
  b = FZ::Bytes.new(setters.to_s)
  (b.u8 % 4).times do
    begin
      case b.u8 % 7
      when 0 then d.stroke = b.str(16)
      when 1 then d.fill = b.str(16)
      when 2 then d.density = b.str(16)
      when 3 then d.pointsize = b.float
      when 4 then d.gravity = b.pick(Magick::GravityType.values)
      when 5 then d.affine = Magick::AffineMatrix.new(b.float, b.float, b.float, b.float, b.float, b.float)
      when 6 then d.stroke_width = b.float
      end
    rescue StandardError
      nil
    end
  end
  begin
    d.primitive(prim.to_s)
    d.draw(img)
  rescue StandardError
    nil
  end
  if text && !text.empty?
    begin
      d2 = Magick::Draw.new
      d2.annotate(img, 0, 0, 1, 1, text)
    rescue StandardError
      nil
    end
    begin
      Magick::Draw.new.get_type_metrics(img, text)
    rescue StandardError
      nil
    end
  end
  d.inspect
rescue StandardError
  nil
ensure
  FZ.destroy(img) if img
end
