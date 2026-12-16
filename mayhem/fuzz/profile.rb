# Image profiles and properties: profile!(name, blob) with a fuzz blob, then read them back through
# each_profile, the IPTC/EXIF helpers and properties; plus property setters.
NAMES = %w[iptc icc icm exif 8bim xmp app1 8BIMTEXT iptc:caption *].freeze

def fuzz_one(s)
  b = FZ::Bytes.new(s)
  img = Magick::Image.new(4, 4)
  op = b.u8 % 4
  name = b.u8.odd? ? b.pick(NAMES) : b.str(12)
  key = b.str(16)
  val = b.str(32)
  blob = b.rest
  case op
  when 0
    img.profile!(name, blob)
  when 1
    img.color_profile = blob
    img.color_profile
  when 2
    img.iptc_profile = blob
    img.iptc_profile
  when 3
    img[key] = val
    img[key]
  end
  img.each_profile { |n, v| [n, v&.bytesize] }
  img.get_exif_by_entry
  img.get_exif_by_number
  img.get_iptc_dataset(Magick::IPTC::Application::Caption) if defined?(Magick::IPTC::Application::Caption)
  img.properties
rescue StandardError
  nil
ensure
  FZ.destroy(img) if img
end
