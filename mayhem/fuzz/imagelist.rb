# Magick::ImageList from a (multi-frame) blob, then list operations chosen by the first byte.
def fuzz_one(s)
  b = FZ::Bytes.new(s)
  ops = b.u8
  geom = b.str(16)
  il = Magick::ImageList.new
  il.from_blob(b.rest)
  out = []
  case ops % 7
  when 0 then out << il.append(ops.odd?)
  when 1 then out << il.flatten_images
  when 2 then out.concat(il.coalesce.to_a)
  when 3 then out.concat(il.optimize_layers(Magick::OptimizeLayer).to_a)
  when 4 then out.concat(il.montage { |m| m.geometry = geom; m.tile = '2x2' }.to_a)
  when 5 then il.to_blob
  when 6 then out.concat(Marshal.load(Marshal.dump(il)).to_a)
  end
rescue StandardError
  nil
ensure
  FZ.destroy(il.to_a) if il
  FZ.destroy(out) if out
end
